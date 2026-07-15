import SwiftUI

struct StudyView: View {
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                ExamCountdownView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                DailyGoalView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 12)
            .padding(.top, 10)

            PersistentHSplitView(autosaveName: "study.outer",
                                 firstMin: 320,
                                 secondMin: 420,
                                 initialLeftFraction: 0.30) {
                TimerView()
            } second: {
                PlaylistView()
            }
        }
    }
}
