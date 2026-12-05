import Accelerate
import Foundation

/// The live clips' meaning vectors in memory, as float32 rows, for brute-force cosine search. A few thousand clips
/// are a few MB; `ClipStore` loads it for the first meaning search and drops it on any change or when the panel
/// closes.
nonisolated struct ClipVectorPool: Sendable {
    let ids: [ClipID]
    let kinds: [ClipKind]
    let modality: [Modality]
    /// `ids.count` rows of `Vectors.dimension` floats, row-major.
    let matrix: [Float]

    var isEmpty: Bool { ids.isEmpty }

    /// Cosine similarity of `query` (L2-normalized) with every row (all L2-normalized): one matrix-vector product.
    func cosines(_ query: [Float]) -> [Float] {
        let rows = ids.count
        guard rows > 0, query.count == Vectors.dimension else { return [] }
        var scores = [Float](repeating: 0, count: rows)
        matrix.withUnsafeBufferPointer { matrix in
            query.withUnsafeBufferPointer { query in
                scores.withUnsafeMutableBufferPointer { scores in
                    // (rows × 768) · (768 × 1)
                    vDSP_mmul(matrix.baseAddress!, 1, query.baseAddress!, 1, scores.baseAddress!, 1,
                              vDSP_Length(rows), 1, vDSP_Length(Vectors.dimension))
                }
            }
        }
        return scores
    }

    /// A stored `vec` blob (`Vectors.half`) as floats, or nil when it isn't one vector's worth.
    static func floats(fromHalfBlob blob: Data) -> [Float]? {
        guard blob.count == Vectors.dimension * MemoryLayout<Float16>.size else { return nil }
        var floats = [Float](repeating: 0, count: Vectors.dimension)
        blob.withUnsafeBytes { raw in
            floats.withUnsafeMutableBufferPointer { out in
                Vectors.floats(fromHalf: raw.bindMemory(to: Float16.self).baseAddress!, count: Vectors.dimension,
                               to: out.baseAddress!)
            }
        }
        return floats
    }
}
