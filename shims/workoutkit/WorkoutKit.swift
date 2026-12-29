// WorkoutKit (iOS 17) does not exist on iOS 16. It describes workouts for the Workout app of an Apple Watch. Strava has its types inside
// types of its own, which iOS sets up at launch, and ended there (issue 128). Here they keep what they are given. Nothing can be
// scheduled: isSupported says so, which apps are to ask first. Module WorkoutKit.
import Foundation
import HealthKit

public enum WorkoutAlertMetric: Equatable, Hashable, Sendable {
    case current, average
    public static var countPerMinute: UnitFrequency { UnitFrequency(symbol: "count/min", converter: UnitConverterLinear(coefficient: 1.0 / 60)) }
}
public protocol WorkoutAlert: Hashable, Sendable {
    var metric: WorkoutAlertMetric { get }
    func supports(activity: HKWorkoutActivityType, location: HKWorkoutSessionLocationType) -> Bool
}
extension WorkoutAlert {
    public func supports(activity: HKWorkoutActivityType, location: HKWorkoutSessionLocationType) -> Bool { false }
}
private func range<U: Dimension>(_ r: ClosedRange<Double>, _ unit: U) -> ClosedRange<Measurement<U>> {
    Measurement(value: r.lowerBound, unit: unit)...Measurement(value: r.upperBound, unit: unit)
}

public struct HeartRateRangeAlert: WorkoutAlert {
    public var target: ClosedRange<Measurement<UnitFrequency>>
    public var metric: WorkoutAlertMetric { .current }
    public init(target: ClosedRange<Measurement<UnitFrequency>>) { self.target = target }
}
extension WorkoutAlert where Self == HeartRateRangeAlert {
    public static func heartRate(_ r: ClosedRange<Double>, unit: UnitFrequency = WorkoutAlertMetric.countPerMinute) -> Self { Self(target: range(r, unit)) }
}
public struct HeartRateZoneAlert: WorkoutAlert {
    public var zone: Int
    public var metric: WorkoutAlertMetric { .current }
    public init(zone: Int) { self.zone = zone }
}
extension WorkoutAlert where Self == HeartRateZoneAlert { public static func heartRate(zone: Int) -> Self { Self(zone: zone) } }

public struct CadenceThresholdAlert: WorkoutAlert {
    public var target: Measurement<UnitFrequency>
    public var metric: WorkoutAlertMetric { .current }
    public init(target: Measurement<UnitFrequency>) { self.target = target }
}
extension WorkoutAlert where Self == CadenceThresholdAlert {
    public static func cadence(_ value: Double, unit: UnitFrequency = WorkoutAlertMetric.countPerMinute) -> Self { Self(target: Measurement(value: value, unit: unit)) }
}
public struct CadenceRangeAlert: WorkoutAlert {
    public var target: ClosedRange<Measurement<UnitFrequency>>
    public var metric: WorkoutAlertMetric { .current }
    public init(target: ClosedRange<Measurement<UnitFrequency>>) { self.target = target }
}
extension WorkoutAlert where Self == CadenceRangeAlert {
    public static func cadence(_ r: ClosedRange<Double>, unit: UnitFrequency = WorkoutAlertMetric.countPerMinute) -> Self { Self(target: range(r, unit)) }
}

public struct PowerThresholdAlert: WorkoutAlert {
    public var target: Measurement<UnitPower>
    public var metric: WorkoutAlertMetric
    public init(target: Measurement<UnitPower>) { self.init(target: target, metric: .current) }
    public init(target: Measurement<UnitPower>, metric: WorkoutAlertMetric) { self.target = target; self.metric = metric }
}
extension WorkoutAlert where Self == PowerThresholdAlert {
    public static func power(_ value: Double, unit: UnitPower) -> Self { Self(target: Measurement(value: value, unit: unit)) }
    public static func power(_ value: Double, unit: UnitPower, metric: WorkoutAlertMetric) -> Self { Self(target: Measurement(value: value, unit: unit), metric: metric) }
}
public struct PowerRangeAlert: WorkoutAlert {
    public var target: ClosedRange<Measurement<UnitPower>>
    public var metric: WorkoutAlertMetric
    public init(target: ClosedRange<Measurement<UnitPower>>) { self.init(target: target, metric: .current) }
    public init(target: ClosedRange<Measurement<UnitPower>>, metric: WorkoutAlertMetric) { self.target = target; self.metric = metric }
}
extension WorkoutAlert where Self == PowerRangeAlert {
    public static func power(_ r: ClosedRange<Double>, unit: UnitPower) -> Self { Self(target: range(r, unit)) }
    public static func power(_ r: ClosedRange<Double>, unit: UnitPower, metric: WorkoutAlertMetric) -> Self { Self(target: range(r, unit), metric: metric) }
}
public struct PowerZoneAlert: WorkoutAlert {
    public var zone: Int
    public var metric: WorkoutAlertMetric { .current }
    public init(zone: Int) { self.zone = zone }
}
extension WorkoutAlert where Self == PowerZoneAlert { public static func power(zone: Int) -> Self { Self(zone: zone) } }

public struct SpeedThresholdAlert: WorkoutAlert {
    public var target: Measurement<UnitSpeed>
    public var metric: WorkoutAlertMetric
    public init(target: Measurement<UnitSpeed>, metric: WorkoutAlertMetric) { self.target = target; self.metric = metric }
}
extension WorkoutAlert where Self == SpeedThresholdAlert {
    public static func speed(_ value: Double, unit: UnitSpeed, metric: WorkoutAlertMetric = .current) -> Self { Self(target: Measurement(value: value, unit: unit), metric: metric) }
}
public struct SpeedRangeAlert: WorkoutAlert {
    public var target: ClosedRange<Measurement<UnitSpeed>>
    public var metric: WorkoutAlertMetric
    public init(target: ClosedRange<Measurement<UnitSpeed>>, metric: WorkoutAlertMetric) { self.target = target; self.metric = metric }
}
extension WorkoutAlert where Self == SpeedRangeAlert {
    public static func speed(_ r: ClosedRange<Double>, unit: UnitSpeed, metric: WorkoutAlertMetric = .current) -> Self { Self(target: range(r, unit), metric: metric) }
}

public enum WorkoutGoal: Equatable, Hashable, Sendable {
    case open
    case distance(Double, UnitLength)
    case time(Double, UnitDuration)
    case energy(Double, UnitEnergy)
    case poolSwimDistanceWithTime(Measurement<UnitLength>, Measurement<UnitDuration>)
}
public struct WorkoutStep: Equatable, Hashable, Sendable {
    public var goal: WorkoutGoal
    public var alert: (any WorkoutAlert)?
    public var displayName: String?
    public init(goal: WorkoutGoal = .open, alert: (any WorkoutAlert)? = nil) { self.init(goal: goal, alert: alert, displayName: nil) }
    public init(goal: WorkoutGoal = .open, alert: (any WorkoutAlert)? = nil, displayName: String? = nil) { self.goal = goal; self.alert = alert; self.displayName = displayName }
    private var key: AnyHashable? { alert.map { AnyHashable($0) } }
    public static func == (lhs: WorkoutStep, rhs: WorkoutStep) -> Bool { lhs.goal == rhs.goal && lhs.key == rhs.key && lhs.displayName == rhs.displayName }
    public func hash(into hasher: inout Hasher) { hasher.combine(goal); hasher.combine(key); hasher.combine(displayName) }
}
public struct IntervalStep: Equatable, Hashable, Sendable {
    public enum Purpose: Sendable { case work, recovery }
    public var purpose: Purpose
    public var step: WorkoutStep
    public init(_ purpose: Purpose, step: WorkoutStep) { self.purpose = purpose; self.step = step }
    public init(_ purpose: Purpose, goal: WorkoutGoal = .open, alert: (any WorkoutAlert)? = nil) { self.init(purpose, step: WorkoutStep(goal: goal, alert: alert, displayName: nil)) }
}
public struct IntervalBlock: Equatable, Hashable, Sendable {
    public var steps: [IntervalStep]
    public var iterations: Int
    public init(steps: [IntervalStep] = [], iterations: Int = 1) { self.steps = steps; self.iterations = iterations }
}

// Nothing is supported where nothing can be scheduled.
public struct CustomWorkout: Equatable, Hashable, Sendable {
    public static func supportsActivity(_ activity: HKWorkoutActivityType) -> Bool { false }
    public static func supportsAlert(_ alert: any WorkoutAlert, activity: HKWorkoutActivityType, location: HKWorkoutSessionLocationType = .unknown) -> Bool { false }
    public static func supportsGoal(_ goal: WorkoutGoal, activity: HKWorkoutActivityType, location: HKWorkoutSessionLocationType = .unknown) -> Bool { false }
    public var activity: HKWorkoutActivityType
    public var location: HKWorkoutSessionLocationType
    public var displayName: String?
    public var warmup: WorkoutStep?
    public var blocks: [IntervalBlock]
    public var cooldown: WorkoutStep?
    public init(activity: HKWorkoutActivityType, location: HKWorkoutSessionLocationType = .unknown, displayName: String? = nil, warmup: WorkoutStep? = nil, blocks: [IntervalBlock] = [], cooldown: WorkoutStep? = nil) {
        self.activity = activity; self.location = location; self.displayName = displayName; self.warmup = warmup; self.blocks = blocks; self.cooldown = cooldown
    }
}
public struct PacerWorkout: Equatable, Hashable, Sendable {
    public static func supportsActivity(_ activity: HKWorkoutActivityType) -> Bool { false }
    public var activity: HKWorkoutActivityType
    public var location: HKWorkoutSessionLocationType
    public var distance: Measurement<UnitLength>
    public var time: Measurement<UnitDuration>
    public init(activity: HKWorkoutActivityType, location: HKWorkoutSessionLocationType = .unknown, distance: Measurement<UnitLength>, time: Measurement<UnitDuration>) {
        self.activity = activity; self.location = location; self.distance = distance; self.time = time
    }
}
public struct SingleGoalWorkout: Equatable, Hashable, Sendable {
    public static func supportsActivity(_ activity: HKWorkoutActivityType) -> Bool { false }
    public static func supportsGoal(_ goal: WorkoutGoal, activity: HKWorkoutActivityType, location: HKWorkoutSessionLocationType = .unknown) -> Bool { false }
    public var activity: HKWorkoutActivityType
    public var location: HKWorkoutSessionLocationType
    public var swimmingLocation: HKWorkoutSwimmingLocationType
    public var goal: WorkoutGoal
    public init(activity: HKWorkoutActivityType, location: HKWorkoutSessionLocationType = .unknown, swimmingLocation: HKWorkoutSwimmingLocationType = .unknown, goal: WorkoutGoal = .open) {
        self.activity = activity; self.location = location; self.swimmingLocation = swimmingLocation; self.goal = goal
    }
}
public struct SwimBikeRunWorkout: Equatable, Hashable, Sendable {
    public enum Activity: Equatable, Hashable, Sendable {
        case swimming(HKWorkoutSwimmingLocationType)
        case cycling(HKWorkoutSessionLocationType)
        case running(HKWorkoutSessionLocationType)
    }
    public static func supportsActivityOrdering(_ activities: [Activity]) -> Bool { false }
    public var activities: [Activity]
    public var displayName: String?
    public init(activities: [Activity], displayName: String? = nil) { self.activities = activities; self.displayName = displayName }
}

public struct WorkoutPlan: Equatable, Hashable, Sendable, Identifiable {
    public enum Workout: Equatable, Hashable, Sendable {
        case goal(SingleGoalWorkout)
        case custom(CustomWorkout)
        case pacer(PacerWorkout)
        case swimBikeRun(SwimBikeRunWorkout)
        public var activity: HKWorkoutActivityType {
            switch self {
            case .goal(let w): return w.activity
            case .custom(let w): return w.activity
            case .pacer(let w): return w.activity
            case .swimBikeRun: return HKWorkoutActivityType(rawValue: 82)!       // swimBikeRun
            }
        }
    }
    public var workout: Workout
    public var id: UUID
    public init(_ workout: Workout, id: UUID = UUID()) { self.workout = workout; self.id = id }
    public init(from data: Data) throws { throw StateError.workoutApplicationNotInstalled }
    public var dataRepresentation: Data { get throws { throw StateError.workoutApplicationNotInstalled } }
    public func openInWorkoutApp() async throws { throw StateError.workoutApplicationNotInstalled }
}
public struct ScheduledWorkoutPlan: Equatable, Hashable, Sendable {
    public var plan: WorkoutPlan
    public var date: DateComponents
    public var complete: Bool
    public init(_ plan: WorkoutPlan, date: DateComponents) { self.plan = plan; self.date = date; complete = false }
}
public enum StateError: Error { case watchNotPaired, workoutApplicationNotInstalled }

public final class WorkoutScheduler: Sendable {
    public static let shared = WorkoutScheduler()
    public static let maxAllowedScheduledWorkoutCount = 50
    public static var isSupported: Bool { false }
    init() {}
    public var scheduledWorkouts: [ScheduledWorkoutPlan] { get async { [] } }
    public func schedule(_ workout: WorkoutPlan, at: DateComponents) async {}
    public func remove(_ workout: WorkoutPlan, at: DateComponents) async {}
    public func markComplete(_ workout: WorkoutPlan, at: DateComponents) async {}
    public func removeAllWorkouts() async {}
    public enum AuthorizationState: Int { case notDetermined, restricted, denied, authorized }
    public var authorizationState: AuthorizationState { get async { .restricted } }
    public func requestAuthorization() async -> AuthorizationState { .restricted }
}
extension HKWorkout { public var workoutPlan: WorkoutPlan? { get async throws { nil } } }
