import SwiftUI
import SchulwegCore

struct SettingsView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        Form {
            Section("Pünktlichkeit") {
                Stepper("Pünktlich bis \(model.settings.punctualThreshold) min Verspätung",
                        value: $model.settings.punctualThreshold, in: 0...10)
                Stepper("Ankunft an der Schule spätestens \(TimeFmt.hmString(minuteOfDay: model.settings.schoolArrivalDeadline))",
                        value: $model.settings.schoolArrivalDeadline, in: 6 * 60...9 * 60, step: 5)
            }
            Section("Umstiege") {
                Stepper("Knapp unter \(model.settings.tightBuffer) min Puffer", value: $model.settings.tightBuffer, in: 0...10)
                Stepper("Verpasst unter \(model.settings.missedBelow) min Puffer", value: $model.settings.missedBelow, in: -3...5)
            }
            Section("Daten") {
                Toggle("Nur vollständig aufgezeichnete Verbindungen werten", isOn: $model.settings.onlyCompleteTrips)
                Toggle("Nur Montag bis Freitag", isOn: $model.weekdaysOnly)
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .padding()
    }
}
