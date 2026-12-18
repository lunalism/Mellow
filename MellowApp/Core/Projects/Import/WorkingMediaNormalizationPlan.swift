import Foundation

// Phase 6 Step 4A — the deterministic normalization plan for one accepted, normalization-required
// item (ADR-045 §2 / §3 / §7, ADR-047 Decision 1, ADR-048, ADR-049). Pure: it consumes the Step 3 accepted
// item and never opens, copies, decodes, encodes or publishes media. The AVFoundation normalizer
// (Step 4B) configures itself from a plan; it does not re-derive any of these facts. Product
// eligibility (raster feasibility, audio reliability) is decided by preflight, never here.

enum WorkingMediaAudioStrategy: Hashable, Sendable {
    /// The source has no audio track; the output has none either and no silence is synthesized.
    case none
    /// The source `aac ` track is carried without re-encoding (ADR-045 §3, ADR-048).
    case passthroughAAC
    /// Any other reliably inspected format is transcoded with these settings (ADR-048).
    case transcode(WorkingMediaAudioTranscodeSettings)
}

/// Why no plan exists. These guard construction invariants only: in the normal pipeline preflight
/// has already rejected every ineligible source, so none of them is a product-level rejection.
/// No case carries user copy.
enum WorkingMediaPlanError: Error, Hashable, Sendable {
    /// The item is a fast-path copy; normalization never applies to it (ADR-045 §6).
    case fastPathItem
    case emptyNormalizationReasons
    /// The facts do not pass preflight (forged input; Step 3 never accepts such an item).
    case rejectedByPreflight(ImportPreflightRejection)
    /// The path's reasons, render path or duration disagree with the preflight verdict for the same
    /// facts, or a derived value contradicts that verdict.
    case preflightMismatch
    /// ADR-058: a long source has no chosen range yet, or a range was given for a source that takes none.
    case segmentMismatch
}

/// Immutable facts the normalizer needs. Only `WorkingMediaPlanBuilder` constructs one, so every
/// plan carries the canonical contract and validated, mutually consistent facts.
struct WorkingMediaNormalizationPlan: Hashable, Sendable {
    let contract: SDRWorkingMediaContract
    /// Canonical order exactly as Step 3 reported it (HDR → frame rate → raster → audio transcode).
    /// An `.audioTranscode`-only plan still produces the full canonical video output.
    let reasons: [ImportNormalizationReason]
    /// ADR-049: the built-in tone-mapping compositor (full aperture) or geometry-only SDR rendering
    /// (non-full aperture). It never changes raster, cadence, audio, duration or validation.
    let renderPath: WorkingMediaRenderPath
    /// The source's encoded raster, clean aperture and pixel aspect ratio, as preflight judged them.
    let aperture: ImportApertureGeometry
    /// The duration the output covers: the whole source, or the chosen range's duration (ADR-058). It is the session
    /// end, the cadence end and the basis of the accepted output window.
    let sourceDuration: MediaTime
    /// ADR-058: where the chosen range starts in the source timeline; nil for a whole-source plan. The output timeline
    /// starts at zero at this source time.
    let segmentStart: MediaTime?
    let acceptedOutputDuration: ClosedRange<MediaTime>
    /// The transform the presentation raster was derived from; it is baked into pixels and the
    /// output carries `contract.outputTransform` (identity).
    let sourcePresentationTransform: ImportAffineTransform
    /// The same `WorkingMediaRasterPolicy` result preflight judged feasible.
    let raster: WorkingMediaRasterPlan
    /// Resolved per ADR-048 Decision 3; never shorter than 1/30 s.
    let outputFrameDuration: MediaTime
    let audio: WorkingMediaAudioStrategy

    fileprivate init(
        reasons: [ImportNormalizationReason], renderPath: WorkingMediaRenderPath, aperture: ImportApertureGeometry,
        sourceDuration: MediaTime, segmentStart: MediaTime?, sourcePresentationTransform: ImportAffineTransform,
        raster: WorkingMediaRasterPlan, outputFrameDuration: MediaTime, audio: WorkingMediaAudioStrategy
    ) {
        contract = .canonical
        self.reasons = reasons
        self.renderPath = renderPath
        self.aperture = aperture
        self.sourceDuration = sourceDuration
        self.segmentStart = segmentStart
        acceptedOutputDuration = contract.acceptedOutputDuration(forSource: sourceDuration)
        self.sourcePresentationTransform = sourcePresentationTransform
        self.raster = raster
        self.outputFrameDuration = outputFrameDuration
        self.audio = audio
    }
}

enum WorkingMediaPlanBuilder {
    /// The production entry point: a Step 3 accepted item, whose path is authoritative.
    static func plan(for item: ImportAcceptedItem) throws -> WorkingMediaNormalizationPlan {
        if item.requiresRangeSelection { throw WorkingMediaPlanError.segmentMismatch }
        return try plan(preparationPath: item.preparationPath, facts: item.facts, sourceDuration: item.fullSourceDuration, segment: item.segment)
    }

    /// The same validation over the item's parts. Every input is re-checked against the preflight
    /// verdict for `facts`, so no combination a caller can assemble yields a plan that Step 3 would
    /// not have produced.
    ///
    /// `sourceDuration` is always the whole inspected source. A source with the `.segment` reason needs `segment`
    /// (ADR-058) and every other source must not have one; the plan then covers only the range.
    static func plan(preparationPath: ImportPreparationPath, facts: ImportSourceFacts, sourceDuration: MediaTime,
                     segment: ImportSourceSegment? = nil) throws -> WorkingMediaNormalizationPlan {
        guard let (reasons, renderPath) = preparationPath.normalization else { throw WorkingMediaPlanError.fastPathItem }
        guard !reasons.isEmpty else { throw WorkingMediaPlanError.emptyNormalizationReasons }

        switch ImportPreflightClassifier.classify(facts) {
        case .rejected(let rejection):
            throw WorkingMediaPlanError.rejectedByPreflight(rejection)
        case .readyFastPath:
            throw WorkingMediaPlanError.preflightMismatch
        case .normalizationRequired(let verdictReasons, let verdictPath, let verdictDuration):
            guard verdictReasons == reasons, verdictPath == renderPath, verdictDuration == sourceDuration else {
                throw WorkingMediaPlanError.preflightMismatch
            }
        }
        // Step 8 chose a path, so the aperture is reliable; the guard only keeps construction total.
        guard let aperture = facts.aperture.geometry else { throw WorkingMediaPlanError.preflightMismatch }

        // Preflight passed, so the shared raster plan exists and is feasible; the guard only keeps
        // construction total.
        let size = facts.presentationSize
        guard let raster = WorkingMediaRasterPolicy.plan(forPresentation: WorkingMediaRaster(width: size.width, height: size.height)),
              raster.isFeasible
        else { throw WorkingMediaPlanError.preflightMismatch }

        // ADR-058: the range exists exactly when the source is long, and lies inside it with the clip bounds.
        let isLong = reasons.contains(.segment)
        guard isLong == (segment != nil) else { throw WorkingMediaPlanError.segmentMismatch }
        if let segment {
            guard (try? ImportSourceSegment(start: segment.start, duration: segment.duration, within: sourceDuration)) != nil else {
                throw WorkingMediaPlanError.segmentMismatch
            }
        }

        let contract = SDRWorkingMediaContract.canonical
        let audio: WorkingMediaAudioStrategy
        switch ImportPreflightClassifier.assessAudio(facts) {
        case .noAudio:
            audio = .none
        case .passthroughAAC where segment != nil:
            // ADR-058: a cut range is decoded and re-encoded with the ADR-048 transcode settings, so the cut is
            // sample-accurate (no whole-packet passthrough, priming or trim attachments at the range edges).
            guard let channels = facts.audio?.channelCount, let settings = contract.audioTranscodeSettings(sourceChannelCount: channels) else {
                throw WorkingMediaPlanError.preflightMismatch
            }
            audio = .transcode(settings)
        case .passthroughAAC:
            audio = .passthroughAAC
        case .transcode(let channelCount):
            guard let settings = contract.audioTranscodeSettings(sourceChannelCount: channelCount) else { throw WorkingMediaPlanError.preflightMismatch }
            audio = .transcode(settings)
        case .unreliable:
            throw WorkingMediaPlanError.preflightMismatch
        }

        return WorkingMediaNormalizationPlan(
            reasons: reasons, renderPath: renderPath, aperture: aperture,
            sourceDuration: segment?.duration ?? sourceDuration, segmentStart: segment?.start,
            sourcePresentationTransform: facts.preferredTransform,
            raster: raster,
            outputFrameDuration: contract.outputFrameDuration(sourceMinimumFrameDuration: facts.minimumFrameDuration, nominalFrameRate: facts.nominalFrameRate),
            audio: audio
        )
    }
}
