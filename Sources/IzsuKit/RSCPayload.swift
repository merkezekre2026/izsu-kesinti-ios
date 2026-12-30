import Foundation

/// Reader for the React Server Components stream that izsu.gov.tr renders its pages from.
///
/// The stream is a list of rows, `<hex id>:<payload>`. Text rows (`T<hex length>,`) are length-prefixed
/// and have no newline terminator; all other rows end at the next newline. Strings such as "$1a" point
/// to another row, and "$$…" is an escaped dollar sign.
struct RSCPayload {
    private(set) var texts: [String: String] = [:]
    private(set) var models: [String: Any] = [:]

    init(_ data: Data) {
        let bytes = [UInt8](data)
        var index = 0
        while index < bytes.count {
            guard let colon = bytes[index...].firstIndex(of: UInt8(ascii: ":")) else { break }
            let id = String(decoding: bytes[index..<colon], as: UTF8.self)
            var cursor = colon + 1
            if cursor < bytes.count, bytes[cursor] == UInt8(ascii: "T"),
               let comma = bytes[cursor...].firstIndex(of: UInt8(ascii: ",")),
               let length = Int(String(decoding: bytes[(cursor + 1)..<comma], as: UTF8.self), radix: 16),
               length >= 0, comma + 1 + length <= bytes.count {
                texts[id] = String(decoding: bytes[(comma + 1)..<(comma + 1 + length)], as: UTF8.self)
                index = comma + 1 + length
                continue
            }
            let newline = bytes[cursor...].firstIndex(of: UInt8(ascii: "\n")) ?? bytes.count
            if cursor < newline, bytes[cursor] == UInt8(ascii: "[") || bytes[cursor] == UInt8(ascii: "{"),
               let value = try? JSONSerialization.jsonObject(with: Data(bytes[cursor..<newline])) {
                models[id] = value
            }
            cursor = newline + 1
            index = cursor
        }
    }

    /// Rebuilds the stream from the `self.__next_f.push([1,"…"])` scripts of a full HTML page.
    static func stream(fromHTML html: String) -> Data {
        var stream = ""
        let marker = "self.__next_f.push([1,"
        var rest = Substring(html)
        while let start = rest.range(of: marker) {
            rest = rest[start.upperBound...]
            guard let end = rest.range(of: "])</script>") else { break }
            let literal = String(rest[..<end.lowerBound])
            if let chunk = try? JSONSerialization.jsonObject(with: Data(literal.utf8), options: .fragmentsAllowed) as? String {
                stream += chunk
            }
            rest = rest[end.upperBound...]
        }
        return Data(stream.utf8)
    }

    /// First value stored under `key` anywhere in the tree, with references resolved.
    func value(forKey key: String) -> Any? {
        for id in models.keys.sorted() {
            if let found = search(models[id] as Any, for: key) { return resolve(found, depth: 0) }
        }
        return nil
    }

    private func search(_ node: Any, for key: String) -> Any? {
        if let dictionary = node as? [String: Any] {
            if let hit = dictionary[key] { return hit }
            for child in dictionary.values {
                if let hit = search(child, for: key) { return hit }
            }
        } else if let array = node as? [Any] {
            for child in array {
                if let hit = search(child, for: key) { return hit }
            }
        }
        return nil
    }

    private func resolve(_ node: Any, depth: Int) -> Any {
        guard depth < 16 else { return node }
        if let string = node as? String {
            guard string.hasPrefix("$") else { return string }
            if string.hasPrefix("$$") { return String(string.dropFirst()) }
            let path = string.dropFirst().split(separator: ":").map(String.init)
            guard let head = path.first else { return string }
            if let text = texts[head] { return text }
            guard var target = models[head] else { return string }
            for part in path.dropFirst() {
                if let dictionary = target as? [String: Any], let next = dictionary[part] {
                    target = next
                } else if let array = target as? [Any], let i = part == "props" ? 3 : Int(part), array.indices.contains(i) {
                    target = array[i]
                } else {
                    return string
                }
            }
            return resolve(target, depth: depth + 1)
        }
        if let array = node as? [Any] { return array.map { resolve($0, depth: depth + 1) } }
        if let dictionary = node as? [String: Any] { return dictionary.mapValues { resolve($0, depth: depth + 1) } }
        return node
    }
}
