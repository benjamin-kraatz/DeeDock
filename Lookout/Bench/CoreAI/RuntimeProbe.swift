import Foundation
import ImageIO

/// `LookoutBench probe-runtime`: the same measurements for llama.cpp and Core AI, one runtime per process, so the two
/// runtimes' memory figures don't mix. `compare-vectors` then reads two runs' `--vectors` files and says how close
/// their vectors are, input by input.
///
/// It measures the full model in both runtimes (text and image towers loaded), the load including each runtime's
/// warm-up, the bench's 30 queries one at a time, its 16 documents in one batch, and one picture at the screenshot
/// and photo budgets (`QueryPicture`, as the app and the indexer size it), and three long documents of about 900, 1,500
/// and 1,900 tokens, which a 1,024-token bundle cuts and llama.cpp's 2,048-token context doesn't.
enum RuntimeProbe {
    /// The inputs' vectors, by input name, for `compare-vectors`.
    struct Vectors: Codable {
        let runtime: String
        var vectors: [String: [Float]] = [:]
    }

    static let warmRuns = 10

    static func run(runtime: BenchRuntime, image: URL?, vectorsFile: URL?) throws {
        let before = ProcessMemory.sample()
        let (embedder, loadSeconds) = try Stopwatch.time { try runtime.makeEmbedder(textOnly: false) }
        defer { embedder.close() }
        print("runtime: \(embedder.info.vectorSource)")
        print(String(format: "load (with warm-up): %.2f s", loadSeconds))
        printMemory("after load", since: before)
        var saved = Vectors(runtime: embedder.info.vectorSource)

        // Queries: one at a time, as the query service gets them. One pass warms up, the next is timed.
        for query in BenchInputs.queries { _ = try embedder.embedTexts([Prompts.query(query)]) }
        var latencies: [Double] = []
        for (index, query) in BenchInputs.queries.enumerated() {
            let (vectors, seconds) = try Stopwatch.time { try embedder.embedTexts([Prompts.query(query)]) }
            latencies.append(seconds * 1000)
            saved.vectors["query.\(index)"] = vectors[0]
        }
        printSamples("warm query", latencies)

        // Documents: one batch of 16, as the indexer hands over a file's chunks.
        let documents = BenchInputs.documents.map { Prompts.document(title: $0.title, text: $0.text) }
        _ = try embedder.embedTexts(documents)
        var batches: [Double] = []
        for _ in 0..<3 {
            let (vectors, seconds) = try Stopwatch.time { try embedder.embedTexts(documents) }
            batches.append(seconds)
            for (index, vector) in vectors.enumerated() { saved.vectors["document.\(index)"] = vector }
        }
        let batch = Samples(batches).median
        print(String(format: "documents: 16 × ~1,500 characters in %.0f ms (median of 3), %.1f documents/s",
                     batch * 1000, Double(documents.count) / batch))

        // A picture at both budgets, sized as the app sizes a picture to search with.
        let file = image ?? ImageProbe.defaultImage
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil) else {
            throw BenchFailure("can't read \(file.path)")
        }
        for (screenshot, name) in [(true, "280"), (false, "140")] {
            let picture = try QueryPicture.make(from: source, screenshot: screenshot)
            let (first, firstSeconds) = try Stopwatch.time { try embedder.embedPictures([picture])[0] }
            guard let vector = first.vector else { throw BenchFailure("picture \(name): \(first.error ?? "no vector")") }
            saved.vectors["picture.\(name)"] = vector
            var runs: [Double] = []
            for _ in 0..<warmRuns { runs.append(try Stopwatch.time { _ = try embedder.embedPictures([picture]) }.seconds * 1000) }
            print(String(format: "picture %@ tokens (%d×%d): first %.0f ms", name, picture.width, picture.height,
                         firstSeconds * 1000))
            printSamples("  warm", runs)
        }
        printMemory("after pictures", since: before)

        // Long documents, one at a time: the bench's documents run together up to about 3,600, 6,000 and 7,600
        // characters (German and English prose runs near 4 characters a token).
        let prose = BenchInputs.documents.map(\.text).joined(separator: "\n\n")
        for (index, characters) in [3600, 6000, 7600].enumerated() {
            var text = prose
            while text.count < characters { text += "\n\n" + prose }
            let document = Prompts.document(title: "Long \(index)", text: String(text.prefix(characters)))
            _ = try embedder.embedTexts([document])
            let (vectors, seconds) = try Stopwatch.time { try embedder.embedTexts([document]) }
            saved.vectors["long.\(index)"] = vectors[0]
            print(String(format: "long document of %d characters: %.0f ms", characters, seconds * 1000))
        }
        if let coreAI = embedder as? CoreAIEmbedder {
            let cut = coreAI.truncated
            print("texts cut at the bundle's limit: \(cut.count) of \(cut.texts), the longest \(cut.longest) tokens")
        }

        if let vectorsFile {
            try JSONEncoder().encode(saved).write(to: vectorsFile)
            print("vectors: \(vectorsFile.path)")
        }
    }

    /// `probe-load`: a steady workload for `seconds` after a warm-up, for `powermetrics` to sample: `documents`
    /// (batches of the 16 documents, as indexing does), `queries` (one query at a time), `pictures` (one
    /// screenshot-sized picture at a time, 280 tokens) or `photos` (one photo-sized picture at a time, 140 tokens). Prints `START` when the timed part begins and the work done at the end.
    static func load(runtime: BenchRuntime, kind: String, seconds: Double, image: URL?) throws {
        let embedder = try runtime.makeEmbedder(textOnly: kind == "queries")
        defer { embedder.close() }
        let documents = BenchInputs.documents.map { Prompts.document(title: $0.title, text: $0.text) }
        let queries = BenchInputs.queries.map(Prompts.query)
        let file = image ?? ImageProbe.defaultImage
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil) else {
            throw BenchFailure("can't read \(file.path)")
        }
        let picture = try QueryPicture.make(from: source, screenshot: kind != "photos")
        let step: () throws -> Int
        switch kind {
        case "documents": step = { _ = try embedder.embedTexts(documents); return documents.count }
        case "queries": step = {
            for query in queries { _ = try embedder.embedTexts([query]) }
            return queries.count
        }
        case "pictures", "photos": step = { _ = try embedder.embedPictures([picture]); return 1 }
        default: throw BenchFailure("--kind must be documents, queries, pictures or photos")
        }
        for _ in 0..<2 { _ = try step() }
        print("START \(embedder.info.vectorSource)")
        let started = DispatchTime.now().uptimeNanoseconds
        var done = 0
        while Double(DispatchTime.now().uptimeNanoseconds - started) / 1e9 < seconds { done += try step() }
        let elapsed = Double(DispatchTime.now().uptimeNanoseconds - started) / 1e9
        print(String(format: "DONE %d %@ in %.1f s: %.2f/s", done, kind, elapsed, Double(done) / elapsed))
    }

    /// How close two runs' vectors are: the cosine of each input both have, by kind, and whether the two runtimes
    /// rank the 16 documents in the same order for each query (the order is what search uses).
    static func compare(_ first: URL, _ second: URL) throws {
        let a = try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: first))
        let b = try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: second))
        print("\(a.runtime)\n  vs \(b.runtime)")
        var byKind: [String: [Double]] = [:]
        for (name, vector) in a.vectors {
            guard let other = b.vectors[name] else { continue }
            let kind = String(name.prefix { $0 != "." })
            byKind[kind, default: []].append(cosine(vector, other))
            if kind == "picture" || kind == "long" { print(String(format: "  %@: cosine %.4f", name, cosine(vector, other))) }
        }
        for (kind, values) in byKind.sorted(by: { $0.key < $1.key }) {
            let samples = Samples(values)
            print(String(format: "  %@ (%d): cosine min %.4f, median %.4f", kind, values.count, samples.min,
                         samples.median))
        }
        // Each query's top document under each runtime: the same answer, or not.
        let documents = (0..<BenchInputs.documents.count).map { "document.\($0)" }
        var same = 0, total = 0
        for index in BenchInputs.queries.indices {
            guard let qa = a.vectors["query.\(index)"], let qb = b.vectors["query.\(index)"] else { continue }
            let topA = documents.max { cosine(qa, a.vectors[$0] ?? []) < cosine(qa, a.vectors[$1] ?? []) }
            let topB = documents.max { cosine(qb, b.vectors[$0] ?? []) < cosine(qb, b.vectors[$1] ?? []) }
            total += 1
            if topA == topB { same += 1 }
        }
        print("  same top document for \(same) of \(total) queries")
    }

    private static func cosine(_ a: [Float], _ b: [Float]) -> Double {
        guard a.count == b.count, !a.isEmpty else { return 0 }
        var dot = 0.0, na = 0.0, nb = 0.0
        for i in a.indices {
            dot += Double(a[i]) * Double(b[i])
            na += Double(a[i]) * Double(a[i])
            nb += Double(b[i]) * Double(b[i])
        }
        return dot / max((na * nb).squareRoot(), 1e-12)
    }

    private static func printSamples(_ label: String, _ milliseconds: [Double]) {
        let samples = Samples(milliseconds)
        print(String(format: "%@: median %.1f ms, p95 %.1f ms, min %.1f, max %.1f", label, samples.median,
                     samples.percentile(95), samples.min, samples.max))
    }

    private static func printMemory(_ stage: String, since before: ProcessMemory?) {
        guard let memory = ProcessMemory.sample() else { return }
        let base = before.map { ProcessMemory.megabytes($0.footprint) } ?? 0
        print(String(format: "memory %@: footprint %.0f MB (+%.0f), peak %.0f MB", stage,
                     ProcessMemory.megabytes(memory.footprint), ProcessMemory.megabytes(memory.footprint) - base,
                     ProcessMemory.megabytes(memory.peakFootprint)))
    }
}
