import Foundation
import UIKit
#if QSV_PRO
import QSVFacePro
#else
import QSVFace
#endif

/// An enrolled person. An immutable snapshot; FaceStore returns fresh copies after changes.
struct Person: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let enrolledAt: Date
    let photoCount: Int
}

/// One search result: an enrolled person and their best FaceTemplate.verify score.
struct Match: Sendable {
    let id: String
    let score: Float
}

/// Enrolled people on this device: face templates, names and face thumbnails. 1:N search
/// compares a probe with every enrolled template using the SDK's FaceTemplate.verify.
///
/// ```
/// faces/people.json   [{id, name, enrolledAt, templates: [FaceTemplate.serialized()]}]
/// faces/<id>.jpg      thumbnail from the first enrollment
/// ```
final class FaceStore: @unchecked Sendable {
    private struct Record: Codable {
        let id: String
        var name: String
        let enrolledAt: Date
        var templates: [Data]
    }

    private let directory: URL
    private let lock = NSLock()
    private var records: [Record] = []
    /// Decoded templates per person ID, in enrollment order.
    private var templates: [String: [FaceTemplate]] = [:]
    private var thumbnails: [String: UIImage] = [:]

    init(directory: URL) {
        self.directory = directory
        load()
    }

    var people: [Person] { locked { records.map(person) } }
    var count: Int { locked { records.count } }

    func person(_ id: String) -> Person? {
        locked { records.first { $0.id == id }.map(person) }
    }

    /// Case-insensitive lookup by name.
    func person(named name: String) -> Person? {
        locked { find(named: name).map(person) }
    }

    /// The face thumbnail saved when the person was first enrolled.
    func thumbnail(_ id: String) -> UIImage? {
        locked {
            if let cached = thumbnails[id] { return cached }
            let image = UIImage(contentsOfFile: thumbnailURL(id).path)
            thumbnails[id] = image
            return image
        }
    }

    /// Enrolls a face. A name that is already enrolled gets this photo as an extra template;
    /// otherwise a new person is created with the face crop as their thumbnail.
    @discardableResult
    func enroll(name: String, template: FaceTemplate, faceCrop: UIImage) throws -> Person {
        try locked {
            let clean = name.trimmed
            if let existing = find(named: clean), let index = records.firstIndex(where: { $0.id == existing.id }) {
                records[index].templates.append(template.serialized())
                templates[existing.id, default: []].append(template)
                try save()
                return person(records[index])
            }
            let record = Record(id: UUID().uuidString, name: clean, enrolledAt: Date(),
                                templates: [template.serialized()])
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try faceCrop.jpegData(compressionQuality: 0.9)?.write(to: thumbnailURL(record.id), options: .atomic)
            records.append(record)
            templates[record.id] = [template]
            try save()
            return person(record)
        }
    }

    /// 1:N search: scores the probe against every enrolled template with FaceTemplate.verify
    /// and returns up to `maxResults` people, highest score first. A person's score is their
    /// best-matching template.
    func search(_ probe: FaceTemplate, maxResults: Int) -> [Match] {
        locked {
            templates.map { id, list in
                Match(id: id, score: list.map { FaceTemplate.verify(probe, $0) }.max() ?? 0)
            }
            .sorted { $0.score > $1.score }
            .prefix(maxResults)
            .map { $0 }
        }
    }

    func delete(_ id: String) throws {
        try locked {
            records.removeAll { $0.id == id }
            templates[id] = nil
            thumbnails[id] = nil
            try? FileManager.default.removeItem(at: thumbnailURL(id))
            try save()
        }
    }

    func deleteAll() throws {
        try locked {
            for record in records { try? FileManager.default.removeItem(at: thumbnailURL(record.id)) }
            records = []
            templates = [:]
            thumbnails = [:]
            try save()
        }
    }

    // MARK: - Storage

    private var peopleURL: URL { directory.appendingPathComponent("people.json") }
    private func thumbnailURL(_ id: String) -> URL { directory.appendingPathComponent("\(id).jpg") }

    private func load() {
        guard let data = try? Data(contentsOf: peopleURL) else { return }
        do {
            let loaded = try JSONDecoder().decode([Record].self, from: data)
            var decoded: [String: [FaceTemplate]] = [:]
            for record in loaded {
                decoded[record.id] = try record.templates.map { try FaceTemplate(serialized: $0) }
            }
            records = loaded.filter { !(decoded[$0.id]?.isEmpty ?? true) }
            templates = decoded
        } catch {
            // Damaged, or saved by a different recognition model: start over.
            records = []
            templates = [:]
        }
    }

    private func save() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(records).write(to: peopleURL, options: [.atomic, .completeFileProtection])
    }

    private func find(named name: String) -> Record? {
        let wanted = name.trimmed
        return records.first { $0.name.compare(wanted, options: .caseInsensitive) == .orderedSame }
    }

    private func person(_ record: Record) -> Person {
        Person(id: record.id, name: record.name, enrolledAt: record.enrolledAt, photoCount: record.templates.count)
    }

    private func locked<T>(_ body: () throws -> T) rethrows -> T {
        lock.lock()
        defer { lock.unlock() }
        return try body()
    }
}
