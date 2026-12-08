/// Domain-level shape of the 30-day challenge.
///
/// These names intentionally match the existing presentation constants so the
/// UI can switch imports in 5B without changing its arithmetic. The presentation
/// mock keeps its own copies until that task removes it.
const int kChallengeDayCount = 30;

const int kChallengeTasksPerDay = 5;

const int kChallengeTotalTaskSlots = kChallengeDayCount * kChallengeTasksPerDay;
