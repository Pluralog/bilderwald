import Foundation

/// One animal as described in `Content/animals.json`.
struct Animal: Decodable, Identifiable, Hashable {
    let id: String
    let name: LocalizedText
    let scientificName: String
    /// Short sentence, shown and spoken when a puzzle is finished.
    let sentence: LocalizedText
    /// Longer text, spoken when the photo on the finished card is tapped.
    let moreInfo: LocalizedText?
    let photo: Photo

    var displayName: String { name.text }
}

/// A photo with crop settings and the attribution required by its license.
struct Photo: Decodable, Hashable {
    /// File name inside `Content/Photos`.
    let file: String
    /// Centre of the crop, 0…1 from the left and from the top.
    let focusX: Double
    let focusY: Double
    /// Crop magnification: 1 shows as much of the photo as possible, 2 half the width.
    let zoom: Double?
    /// File title on Wikimedia Commons.
    let title: String
    let author: String
    let license: String
    let licenseUrl: String
    let source: String
    let changes: LocalizedText

    var licenseURL: URL? { URL(string: licenseUrl) }
    var sourceURL: URL? { URL(string: source) }
}

struct AnimalCatalog: Decodable {
    let habitat: LocalizedText
    let animals: [Animal]
}

/// Parent-facing texts from `Content/parent-info.json`.
struct ParentInfo: Decodable {
    struct Organization: Decodable {
        let name: LocalizedText
        let about: LocalizedText
        /// Person or organization responsible for the app.
        let contact: String?
        let website: String?
        let email: String
    }

    let organization: Organization
    let imprint: LocalizedText
    let privacy: LocalizedText
    let tips: LocalizedList
}

/// Loads all bundled content once at launch.
@Observable
final class ContentStore {
    let catalog: AnimalCatalog
    let parentInfo: ParentInfo?

    var animals: [Animal] { catalog.animals }

    init(bundle: Bundle = .main) {
        catalog = Self.decode(AnimalCatalog.self, resource: "animals.json", bundle: bundle)
            .map { catalog in
                // Skip animals whose photo is missing, so a half-finished entry never crashes the app.
                let usable = catalog.animals.filter { animal in
                    let exists = bundle.url(forResource: animal.photo.file, withExtension: nil) != nil
                    if !exists { print("Bilderwald: photo \(animal.photo.file) for \(animal.id) is missing") }
                    return exists
                }
                return AnimalCatalog(habitat: catalog.habitat, animals: usable)
            } ?? AnimalCatalog(habitat: LocalizedText([:]), animals: [])
        parentInfo = Self.decode(ParentInfo.self, resource: "parent-info.json", bundle: bundle)
    }

    private static func decode<T: Decodable>(_ type: T.Type, resource: String, bundle: Bundle) -> T? {
        guard let url = bundle.url(forResource: resource, withExtension: nil) else {
            assertionFailure("\(resource) is missing from the app bundle")
            return nil
        }
        do {
            return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
        } catch {
            assertionFailure("\(resource) could not be read: \(error)")
            return nil
        }
    }
}
