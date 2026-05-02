import Foundation
import Vision
import UIKit

// MARK: - OpenAI vision response shapes

private struct OpenAIChatResponse: Decodable {
    let choices: [OpenAIChoice]
}

private struct OpenAIChoice: Decodable {
    let message: OpenAIMessage
}

private struct OpenAIMessage: Decodable {
    let content: String?
}

private struct OpenAIFoodRecognitionPayload: Decodable {
    let foods: [OpenAIFoodItem]
}

private struct OpenAIFoodItem: Decodable {
    let name: String
    let confidence: Double
}

// MARK: - Clarifai response shapes

private struct ClarifaiResponse: Decodable {
    let outputs: [ClarifaiOutput]?
    let status: ClarifaiStatus?
}
private struct ClarifaiOutput: Decodable {
    let data: ClarifaiData?
}
private struct ClarifaiData: Decodable {
    let concepts: [ClarifaiConcept]?
}
private struct ClarifaiConcept: Decodable {
    let name: String
    let value: Double
}
private struct ClarifaiStatus: Decodable {
    let code: Int
    let description: String
}

// MARK: - FoodRecognitionService

actor FoodRecognitionService {
    static let shared = FoodRecognitionService()

    private let openAIApiKey: String = {
        Bundle.main.object(forInfoDictionaryKey: "OPENAI_API_KEY") as? String ?? ""
    }()

    private let openAIModel: String = {
        Bundle.main.object(forInfoDictionaryKey: "OPENAI_VISION_MODEL") as? String ?? "gpt-4.1"
    }()

    private let clarifaiApiKey: String = {
        Bundle.main.object(forInfoDictionaryKey: "CLARIFAI_API_KEY") as? String ?? ""
    }()

    // MARK: - Public API

    /// Returns ranked food candidates using the best configured recognizer first.
    func recognizeFood(in image: UIImage) async throws -> [FoodCandidate] {
        var candidates: [FoodCandidate] = []

        if !openAIApiKey.isEmpty, let openAICandidates = try? await classifyWithOpenAI(image: image) {
            candidates.append(contentsOf: openAICandidates)
        }

        if !clarifaiApiKey.isEmpty, let clarifaiCandidates = try? await classifyWithClarifai(image: image) {
            candidates.append(contentsOf: clarifaiCandidates)
        }

        candidates.append(contentsOf: await classifyWithVision(image: image))

        let ranked = normalizedCandidates(candidates)
        guard !ranked.isEmpty else { throw RecognitionError.noFoodDetected }
        return ranked
    }

    // MARK: - OpenAI vision model

    private func classifyWithOpenAI(image: UIImage) async throws -> [FoodCandidate] {
        guard let imageData = resizedJPEGData(from: image, maxDimension: 1280, compressionQuality: 0.78) else {
            throw RecognitionError.imageEncodingFailed
        }

        let dataURL = "data:image/jpeg;base64,\(imageData.base64EncodedString())"
        let url = URL(string: "https://api.openai.com/v1/chat/completions")!

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(openAIApiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 30

        let prompt = """
        Identify visible edible food items in this image for a calorie tracking app.
        Return only JSON in this exact shape:
        {"foods":[{"name":"specific common food name","confidence":0.0}]}
        Rules:
        - Prefer specific foods over broad labels, for example "grilled chicken breast" not "meat".
        - Prefer names that are commonly used in Switzerland, Germany, or Europe when that is the better label for the food.
        - Avoid US-only branding or US-only food names when a European food name is more standard.
        - Include up to 6 likely edible items.
        - Use confidence from 0 to 1.
        - Do not include plates, utensils, packaging, drinks unless they are the main food item.
        - If the image is not food, return {"foods":[]}.
        """

        let body: [String: Any] = [
            "model": openAIModel,
            "temperature": 0,
            "response_format": ["type": "json_object"],
            "messages": [
                [
                    "role": "user",
                    "content": [
                        ["type": "text", "text": prompt],
                        [
                            "type": "image_url",
                            "image_url": [
                                "url": dataURL,
                                "detail": "high"
                            ]
                        ]
                    ]
                ]
            ]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw RecognitionError.apiError
        }

        let decoded = try JSONDecoder().decode(OpenAIChatResponse.self, from: data)
        guard let content = decoded.choices.first?.message.content,
              let payloadData = content.data(using: .utf8) else {
            throw RecognitionError.apiError
        }

        let payload = try JSONDecoder().decode(OpenAIFoodRecognitionPayload.self, from: payloadData)
        return payload.foods.map {
            FoodCandidate(
                name: $0.name.trimmingCharacters(in: .whitespacesAndNewlines).capitalized,
                confidence: max(0, min($0.confidence, 1))
            )
        }
    }

    // MARK: - On-device Vision pass

    private func classifyWithVision(image: UIImage) async -> [FoodCandidate] {
        guard let cgImage = image.cgImage else { return [] }

        return await withCheckedContinuation { continuation in
            let request = VNClassifyImageRequest { request, error in
                guard error == nil,
                      let observations = request.results as? [VNClassificationObservation]
                else {
                    continuation.resume(returning: [])
                    return
                }

                let candidates = observations
                    .filter { $0.confidence > 0.12 }
                    .prefix(10)
                    .map { FoodCandidate(name: $0.identifier.replacingOccurrences(of: "_", with: " ").capitalized,
                                        confidence: Double($0.confidence)) }
                continuation.resume(returning: Array(candidates))
            }

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            try? handler.perform([request])
        }
    }

    // MARK: - Clarifai Food Model

    private func classifyWithClarifai(image: UIImage) async throws -> [FoodCandidate] {
        guard let imageData = resizedJPEGData(from: image, maxDimension: 1280, compressionQuality: 0.78) else {
            throw RecognitionError.imageEncodingFailed
        }

        let base64Image = imageData.base64EncodedString()
        let url = URL(string: "https://api.clarifai.com/v2/models/food-item-recognition/outputs")!

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Key \(clarifaiApiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 20

        let body: [String: Any] = [
            "inputs": [
                ["data": ["image": ["base64": base64Image]]]
            ]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw RecognitionError.apiError
        }

        let decoded = try JSONDecoder().decode(ClarifaiResponse.self, from: data)
        let concepts = decoded.outputs?.first?.data?.concepts ?? []

        return concepts
            .filter { $0.value > 0.12 }
            .prefix(8)
            .map { FoodCandidate(name: $0.name.capitalized, confidence: $0.value) }
    }

    // MARK: - Candidate quality

    private func normalizedCandidates(_ candidates: [FoodCandidate]) -> [FoodCandidate] {
        var bestByName: [String: FoodCandidate] = [:]

        for candidate in candidates {
            let name = cleanedFoodName(candidate.name)
            guard !name.isEmpty, !blockedLabels.contains(name.lowercased()) else { continue }

            let normalized = FoodCandidate(name: name, confidence: candidate.confidence)
            let key = name.lowercased()
            if let existing = bestByName[key] {
                bestByName[key] = existing.confidence >= normalized.confidence ? existing : normalized
            } else {
                bestByName[key] = normalized
            }
        }

        return bestByName.values
            .sorted { $0.confidence > $1.confidence }
            .prefix(6)
            .map { $0 }
    }

    private func cleanedFoodName(_ rawName: String) -> String {
        rawName
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")
            .split(separator: ",")
            .first
            .map(String.init)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .capitalized ?? ""
    }

    private var blockedLabels: Set<String> {
        [
            "food",
            "dish",
            "meal",
            "plate",
            "tableware",
            "container",
            "ingredient",
            "produce",
            "cuisine"
        ]
    }

    private func resizedJPEGData(
        from image: UIImage,
        maxDimension: CGFloat,
        compressionQuality: CGFloat
    ) -> Data? {
        let longestSide = max(image.size.width, image.size.height)
        guard longestSide > maxDimension else {
            return image.jpegData(compressionQuality: compressionQuality)
        }

        let scale = maxDimension / longestSide
        let newSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        let resizedImage = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
        return resizedImage.jpegData(compressionQuality: compressionQuality)
    }
}

// MARK: - Errors

enum RecognitionError: LocalizedError {
    case imageEncodingFailed
    case apiError
    case noFoodDetected

    var errorDescription: String? {
        switch self {
        case .imageEncodingFailed: return "Could not encode the image for recognition."
        case .apiError: return "Food recognition API returned an error."
        case .noFoodDetected: return "No food was detected. Try a clearer photo with the food centered."
        }
    }
}
