/// Lifecycle of a Journey.
///
/// A user has at most one [active] journey. Ending a journey moves it to
/// [ended] and keeps it for history.
enum JourneyStatus { active, ended }
