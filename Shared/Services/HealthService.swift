import Foundation
import Combine
#if os(iOS) || os(watchOS)
import HealthKit
#endif

@MainActor
final class HealthService: ObservableObject {
    @Published private(set) var snapshot = HealthSnapshot.empty
    @Published private(set) var isLoading = false
    @Published private(set) var status = "尚未连接 Apple 健康"
    @Published private(set) var errorMessage: String?
    #if os(iOS) || os(watchOS)
    let healthStore = HKHealthStore()
    private let steps = HKQuantityType.quantityType(forIdentifier: .stepCount)!
    private let exercise = HKQuantityType.quantityType(forIdentifier: .appleExerciseTime)!
    private let sleep = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis)!
    #endif

    func authorize() async -> Bool {
        #if os(iOS) || os(watchOS)
        guard HKHealthStore.isHealthDataAvailable() else {
            status = "此设备不支持 Apple 健康"; return false
        }
        isLoading = true
        errorMessage = nil
        do {
            try await healthStore.requestAuthorization(toShare: [], read: [steps, exercise, sleep])
            // HealthKit intentionally does not reveal whether read access was granted.
            isLoading = false
            await refresh()
            return true
        } catch {
            errorMessage = error.localizedDescription
            status = "健康授权未完成"
            isLoading = false
            return false
        }
        #else
        status = "请在 iPhone 或 Apple Watch 上连接健康数据"
        return false
        #endif
    }

    func refresh() async {
        #if os(iOS) || os(watchOS)
        guard HKHealthStore.isHealthDataAvailable(), !isLoading else { return }
        isLoading = true
        errorMessage = nil
        do {
            let now = Date()
            let start = Calendar.current.startOfDay(for: now)
            async let stepsValue = sum(steps, unit: .count(), start: start, end: now)
            async let minutesValue = sum(exercise, unit: .minute(), start: start, end: now)
            async let sleepValue = sleepSummary(now: now)
            async let activityBaseline = dailyActivityAverage(ending: start)
            let values = try await (stepsValue, minutesValue, sleepValue, activityBaseline)
            snapshot = HealthSnapshot(steps: values.0, exerciseMinutes: values.1, sleepHours: values.2.latest,
                                      activityBaselineMinutes: values.3, sleepBaselineHours: values.2.average, fetchedAt: now)
            status = values.0 == nil && values.1 == nil && values.2.latest == nil
                ? "暂无可读数据，可能尚未授权或没有记录"
                : "已读取当前可用的健康数据"
        } catch {
            snapshot = .empty
            status = "健康数据暂时无法读取"
            errorMessage = error.localizedDescription
        }
        isLoading = false
        #endif
    }

    func clearSnapshot() { snapshot = .empty; status = "尚未连接 Apple 健康" }

    #if os(iOS) || os(watchOS)
    private func sum(_ type: HKQuantityType, unit: HKUnit, start: Date, end: Date) async throws -> Double? {
        try await withCheckedThrowingContinuation { continuation in
            let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
            let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, result, error in
                if let error { continuation.resume(throwing: error) }
                else { continuation.resume(returning: result?.sumQuantity()?.doubleValue(for: unit)) }
            }
            healthStore.execute(query)
        }
    }
    private func dailyActivityAverage(ending end: Date) async throws -> Double? {
        let start = Calendar.current.date(byAdding: .day, value: -7, to: end)!
        return try await withCheckedThrowingContinuation { continuation in
            let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
            let query = HKStatisticsCollectionQuery(quantityType: exercise, quantitySamplePredicate: predicate,
                options: .cumulativeSum, anchorDate: start, intervalComponents: DateComponents(day: 1))
            query.initialResultsHandler = { _, collection, error in
                if let error { continuation.resume(throwing: error); return }
                var days: [Double] = []
                collection?.enumerateStatistics(from: start, to: end.addingTimeInterval(-1)) { statistics, _ in
                    if let value = statistics.sumQuantity()?.doubleValue(for: .minute()) { days.append(value) }
                }
                continuation.resume(returning: days.count >= 3 ? days.reduce(0, +) / Double(days.count) : nil)
            }
            healthStore.execute(query)
        }
    }
    private func sleepSummary(now: Date) async throws -> (latest: Double?, average: Double?) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let firstDay = calendar.date(byAdding: .day, value: -7, to: today)!
        let start = calendar.date(byAdding: .hour, value: -6, to: firstDay)!
        return try await withCheckedThrowingContinuation { continuation in
            let predicate = HKQuery.predicateForSamples(withStart: start, end: now, options: [])
            let query = HKSampleQuery(sampleType: sleep, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, samples, error in
                if let error { continuation.resume(throwing: error); return }
                let intervals = (samples as? [HKCategorySample] ?? []).compactMap { sample -> DateInterval? in
                    let asleepValues: Set<Int> = [HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
                        HKCategoryValueSleepAnalysis.asleepCore.rawValue, HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
                        HKCategoryValueSleepAnalysis.asleepREM.rawValue]
                    guard asleepValues.contains(sample.value) else { return nil }
                    let lower = max(start, sample.startDate), upper = min(now, sample.endDate)
                    return upper > lower ? DateInterval(start: lower, end: upper) : nil
                }
                let nights = SleepIntervals.nightlyHours(intervals, calendar: calendar)
                let historical = nights.filter { $0.key < today && $0.key >= firstDay }.map(\.value)
                let average = historical.count >= 3 ? historical.reduce(0, +) / Double(historical.count) : nil
                continuation.resume(returning: (nights[today], average))
            }
            healthStore.execute(query)
        }
    }
    #endif
}
