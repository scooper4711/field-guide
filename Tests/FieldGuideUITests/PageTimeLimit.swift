import Testing

extension Trait where Self == TimeLimitTrait {
    /// The time a test with a real page gets. Alone it needs a few seconds, but when the whole run stalls, the page
    /// tests stall with it: on GitHub's macOS 26 Mac they have taken 90 seconds from start to end, so a minute is too
    /// short. The limit is only there to end a page that never loads.
    static var pageTimeLimit: Self { .timeLimit(.minutes(3)) }
}
