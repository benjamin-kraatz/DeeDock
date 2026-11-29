import Accelerate
import Foundation

/// The vector math Threads use to compare files by meaning: cosine similarity and the
/// relatedness thresholds.
///
/// Vectors are Lookout's: 768 L2-normalized floats (`LookoutFileVector`). Text and picture vectors
/// score on different scales, so callers compare like with like (``isComparable(_:_:)``).
///
/// The thresholds are first guesses, not measurements: Flix's file-to-file comparisons have no
/// labelled set yet. They live here so tuning one is a one-line change.
nonisolated enum FlixSemanticScoring {
    /// Two text-averaged files this close are about the same work.
    static let relatedText: Float = 0.72
    /// The same for two picture-averaged files, whose scores run higher.
    static let relatedPictures: Float = 0.82

    /// The cosine similarity of two normalized vectors: their dot product. Zero for mismatched or
    /// empty vectors.
    static func cosine(_ a: [Float], _ b: [Float]) -> Float {
        guard a.count == b.count, !a.isEmpty else { return 0 }
        return vDSP.dot(a, b)
    }

    /// Whether two file vectors can be compared: both text-averaged or both picture-averaged.
    static func isComparable(_ a: LookoutFileVector, _ b: LookoutFileVector) -> Bool {
        a.isPicture == b.isPicture
    }

    /// Whether two files are about the same thing, by the threshold for their modality.
    static func areRelated(_ a: LookoutFileVector, _ b: LookoutFileVector) -> Bool {
        guard isComparable(a, b) else { return false }
        return cosine(a.vector, b.vector) >= (a.isPicture ? relatedPictures : relatedText)
    }
}
