import Foundation
import Combine
#if os(watchOS)
import HealthKit

@MainActor
final class WorkoutManager: NSObject, ObservableObject {
    @Published private(set) var isActive = false
    @Published private(set) var isPaused = false
    @Published private(set) var isStarting = false
    @Published private(set) var isFinishing = false
    @Published private(set) var heartRate: Double?
    @Published private(set) var calories: Double?
    @Published var errorMessage: String?
    private let healthStore = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var eventID = UUID()
    private var kind = ActionKind.walk
    private var collectionEnded = false
    private var sessionEnded = false
    private var stopContinuation: CheckedContinuation<Void, Never>?

    var elapsed: TimeInterval { builder?.elapsedTime ?? 0 }

    func start(id: UUID, kind: ActionKind) async -> Bool {
        guard !isActive && !isStarting else { return false }
        isStarting = true
        errorMessage = nil
        defer { isStarting = false }
        do {
            let workout = HKObjectType.workoutType()
            let energy = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned)!
            let heart = HKQuantityType.quantityType(forIdentifier: .heartRate)!
            try await healthStore.requestAuthorization(toShare: [workout, energy], read: [heart, energy])
            guard healthStore.authorizationStatus(for: workout) == .sharingAuthorized else {
                errorMessage = "请允许保存体能训练后再开始。也可以选择不写入健康的「留白五分钟」。"
                return false
            }
            let configuration = HKWorkoutConfiguration()
            switch kind {
            case .walk: configuration.activityType = .walking
            case .run: configuration.activityType = .running
            case .stretch: configuration.activityType = .flexibility
            case .rest: return false
            }
            configuration.locationType = kind == .stretch ? .indoor : .outdoor
            let session = try HKWorkoutSession(healthStore: healthStore, configuration: configuration)
            let builder = session.associatedWorkoutBuilder()
            self.session = session
            self.builder = builder
            self.eventID = id
            self.kind = kind
            collectionEnded = false
            sessionEnded = false
            heartRate = nil
            calories = nil
            session.delegate = self
            builder.delegate = self
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: healthStore, workoutConfiguration: configuration)
            let start = Date()
            session.startActivity(with: start)
            try await beginCollection(builder, at: start)
            isActive = true
            isPaused = false
            return true
        } catch {
            session?.end()
            builder?.discardWorkout()
            session = nil; builder = nil
            errorMessage = "无法开始运动：\(error.localizedDescription)"
            return false
        }
    }
    func togglePause() {
        guard !sessionEnded else { return }
        if isPaused { session?.resume() } else { session?.pause() }
    }
    func finish() async -> ActionCompletion? {
        guard let builder, !isFinishing else { return nil }
        isFinishing = true
        errorMessage = nil
        defer { isFinishing = false }
        do {
            if !sessionEnded, let session {
                if session.state != .stopped && session.state != .ended {
                    await withCheckedContinuation { continuation in
                        stopContinuation = continuation
                        session.stopActivity(with: Date())
                    }
                }
                sessionEnded = true
            }
            if !collectionEnded { try await endCollection(builder, at: Date()); collectionEnded = true }
            let duration = builder.elapsedTime
            _ = try await builder.finishWorkout()
            session?.end()
            let event = ActionCompletion(id: eventID, action: kind, completedAt: Date(), duration: duration, source: .watch)
            clear()
            return event
        } catch {
            errorMessage = "尚未保存运动，请重试：\(error.localizedDescription)"
            return nil
        }
    }
    func discard() {
        session?.end()
        builder?.discardWorkout()
        clear()
    }
    private func clear() {
        session = nil; builder = nil
        isActive = false; isPaused = false
    }
    func recover(_ action: ActiveAction?) async -> ActiveAction? {
        do {
            guard let session = try await healthStore.recoverActiveWorkoutSession() else { return nil }
            let builder = session.associatedWorkoutBuilder()
            self.session = session
            self.builder = builder
            eventID = action?.id ?? UUID()
            switch session.workoutConfiguration.activityType {
            case .running: kind = .run
            case .flexibility: kind = .stretch
            default: kind = .walk
            }
            session.delegate = self
            builder.delegate = self
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: healthStore, workoutConfiguration: session.workoutConfiguration)
            collectionEnded = false
            sessionEnded = session.state == .stopped || session.state == .ended
            isPaused = session.state == .paused
            isActive = true
            return ActiveAction(id: eventID, kind: kind, resumedAt: session.startDate ?? Date())
        } catch { errorMessage = "运动恢复失败：\(error.localizedDescription)"; return nil }
    }
    private func beginCollection(_ builder: HKLiveWorkoutBuilder, at date: Date) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            builder.beginCollection(withStart: date) { success, error in
                if let error { continuation.resume(throwing: error) }
                else if success { continuation.resume() }
                else { continuation.resume(throwing: CocoaError(.coderValueNotFound)) }
            }
        }
    }
    private func endCollection(_ builder: HKLiveWorkoutBuilder, at date: Date) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            builder.endCollection(withEnd: date) { success, error in
                if let error { continuation.resume(throwing: error) }
                else if success { continuation.resume() }
                else { continuation.resume(throwing: CocoaError(.coderValueNotFound)) }
            }
        }
    }
}

extension WorkoutManager: HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {
        Task { @MainActor [weak self] in
            self?.isPaused = toState == .paused
            if toState == .stopped || toState == .ended {
                self?.stopContinuation?.resume()
                self?.stopContinuation = nil
            }
        }
    }
    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        Task { @MainActor [weak self] in
            self?.errorMessage = "运动会话中断：\(error.localizedDescription)"
            self?.stopContinuation?.resume()
            self?.stopContinuation = nil
        }
    }
    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
    nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        let heartType = HKQuantityType.quantityType(forIdentifier: .heartRate)!
        let energyType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned)!
        let heart = workoutBuilder.statistics(for: heartType)?.mostRecentQuantity()?.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
        let calories = workoutBuilder.statistics(for: energyType)?.sumQuantity()?.doubleValue(for: .kilocalorie())
        Task { @MainActor [weak self] in self?.heartRate = heart; self?.calories = calories }
    }
}
#else
/// Enables rendering the real watch UI on macOS without pretending to record workouts.
@MainActor
final class WorkoutManager: ObservableObject {
    @Published var isActive = false
    @Published var isPaused = false
    @Published var isStarting = false
    @Published var isFinishing = false
    @Published var heartRate: Double?
    @Published var calories: Double?
    @Published var errorMessage: String?
    var elapsed: TimeInterval { 0 }
    func start(id: UUID, kind: ActionKind) async -> Bool { false }
    func togglePause() {}
    func finish() async -> ActionCompletion? { nil }
    func discard() {}
}
#endif
