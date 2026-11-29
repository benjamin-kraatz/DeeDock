import Foundation

/// Every language-model task in Flix, with what decides where it may run.
///
/// Each task has a **cost** (cheap: small, bounded input and a short answer; expensive: a large
/// input or real reasoning), a **trigger** (background: runs by itself, once per file or thread;
/// on demand: only when the person asks), and whether its input must **stay on the Mac**
/// (content the person never chose to share: their files read in the background, a picture
/// checked for ID or bank details).
///
/// ``FlixAIRouting`` turns those into an engine. Every task left (all background, all cheap) runs
/// on Apple Intelligence, and by the rule below none of them may ever be sent to a cloud model:
/// background tasks run per file and could add up to thousands of paid calls.
nonisolated enum FlixAITask: String, CaseIterable, Sendable {
    /// A name, emoji, and summary for a thread, from member names and captions.
    case threadName
    /// What a document is and its key facts (due date, total, payment, signature), from its text.
    case documentReading
    /// A caption and name for a picture whose file name says nothing.
    case pictureCaption
    /// Whether a picture shows an ID, bank details, or a secret (the sensitive guard).
    case pictureSensitiveCheck

    nonisolated enum Cost: Sendable { case cheap, expensive }
    nonisolated enum Trigger: Sendable { case background, onDemand }

    var cost: Cost { .cheap }

    var trigger: Trigger { .background }

    /// The input is content the person never chose to send anywhere.
    var staysOnDevice: Bool {
        switch self {
        case .documentReading, .pictureCaption, .pictureSensitiveCheck: true
        case .threadName: false
        }
    }

    /// The `$ai_span_name` AI observability reports (content is never sent, see `FlixLanguageModel`).
    /// Kept stable across renames, so dashboards keep their history.
    var span: String {
        switch self {
        case .threadName: "flix_thread_name"
        case .documentReading: "flix_caption_document"
        case .pictureCaption: "flix_caption_picture"
        case .pictureSensitiveCheck: "flix_sensitive_picture"
        }
    }
}

/// Where a model task runs.
nonisolated enum FlixAIEngine: Sendable {
    /// Apple Intelligence on this Mac: no cost, no network.
    case appleIntelligence
    /// Claude with the person's own key: costs money per call.
    case claude
}

/// The one place that decides which engine runs a task.
nonisolated enum FlixAIRouting {
    /// Whether a task may ever be sent to a cloud model: only expensive tasks the person asked
    /// for, with input they chose to share. Everything else stays on Apple Intelligence, whatever
    /// a later setting says, so cloud cost follows the person's own actions.
    static func mayUseCloud(_ task: FlixAITask) -> Bool {
        task.cost == .expensive && task.trigger == .onDemand && !task.staysOnDevice
    }

    /// The engine for `task`.
    ///
    /// - Parameter cloudChosen: The person chose Claude for tasks that may use it. No such setting
    ///   exists, so every Flix task runs on Apple Intelligence.
    static func engine(for task: FlixAITask, cloudChosen: Bool = false) -> FlixAIEngine {
        cloudChosen && mayUseCloud(task) ? .claude : .appleIntelligence
    }
}
