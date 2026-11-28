import SwiftUI
import SchulwegCore

/// Alle Fahrten mit Details zu Teilstücken und Umstiegen.
struct TripsView: View {
    @EnvironmentObject var model: AppModel
    @State private var selection: Trip.ID?
    @State private var onlyProblems = false

    var body: some View {
        let th = model.settings.punctualThreshold
        let trips = model.trips
            .filter { !onlyProblems || $0.cancelled || $0.missedTransfer || ($0.passengerDelay ?? 0) > th }
            .sorted { $0.plannedDeparture > $1.plannedDeparture }
        VSplitView {
            VStack(alignment: .leading, spacing: 6) {
                Toggle("Nur verspätete, ausgefallene oder mit verpasstem Anschluss", isOn: $onlyProblems)
                    .padding(.horizontal, 12).padding(.top, 8)
                Table(trips, selection: $selection) {
                    TableColumn("Tag") { t in Text(TimeFmt.day(t.serviceDay)).monospacedDigit() }.width(90)
                    TableColumn("Richtung") { t in Text(t.dir.label) }.width(70)
                    TableColumn("Verbindung") { t in Text(t.patternKey).monospacedDigit() }.width(min: 150, ideal: 200)
                    TableColumn("Ab (Soll)") { t in Text(TimeFmt.hm(t.plannedDeparture)).monospacedDigit() }.width(60)
                    TableColumn("Abfahrt") { t in DelayText(delay: t.departureDelay, threshold: th) }.width(65)
                    TableColumn("An (Soll)") { t in Text(t.plannedArrival.map(TimeFmt.hm) ?? "–").monospacedDigit() }.width(60)
                    TableColumn("Ankunft") { t in DelayText(delay: t.passengerDelay, threshold: th) }.width(65)
                    TableColumn("Umstieg") { t in
                        if let tr = t.transfers.first(where: { $0.status != .ok }) ?? t.transfers.first {
                            HStack(spacing: 4) {
                                StatusBadge(status: tr.status)
                                Text(F.minutes(t.minBuffer, signed: false)).monospacedDigit()
                            }
                        } else {
                            Text("direkt").foregroundStyle(.secondary)
                        }
                    }.width(110)
                    TableColumn("Status") { t in
                        if t.cancelled { Text("Ausfall").foregroundStyle(.red) }
                        else if t.missedTransfer { Text(t.replacementLine.map { "Ersatz \($0)" } ?? "Anschluss weg").foregroundStyle(.red) }
                        else if !t.isComplete { Text("unvollständig").foregroundStyle(.secondary) }
                        else { Text("") }
                    }.width(110)
                }
            }
            .frame(minHeight: 220)

            Group {
                if let id = selection, let t = trips.first(where: { $0.id == id }) {
                    TripDetail(trip: t)
                } else {
                    Text("Fahrt auswählen für Details.").foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(minHeight: 200)
        }
    }
}

struct TripDetail: View {
    @EnvironmentObject var model: AppModel
    let trip: Trip

    var body: some View {
        let th = model.settings.punctualThreshold
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("\(TimeFmt.day(trip.serviceDay)) · \(trip.dir.longLabel) · \(trip.patternKey)").font(.title3.bold())
                ForEach(Array(trip.legs.enumerated()), id: \.offset) { i, leg in
                    if i > 0, let tr = trip.transfers.first(where: { $0.index == leg.index }) {
                        HStack(spacing: 8) {
                            Image(systemName: "figure.walk")
                            Text("Umstieg in \(tr.station): Fußweg \(tr.walk) min, Puffer Soll \(F.minutes(tr.plannedBuffer, signed: false)), Ist \(F.minutes(tr.realBuffer, signed: false))")
                            StatusBadge(status: tr.status)
                        }
                        .font(.callout).padding(.leading, 20)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(leg.line).font(.headline).frame(width: 50, alignment: .leading)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text("\(TimeFmt.hm(leg.plannedDeparture)) \(leg.from)").monospacedDigit()
                                DelayText(delay: leg.departureDelay, threshold: th)
                                if let pl = leg.platform { Text("Steig \(pl)").foregroundStyle(.secondary) }
                            }
                            HStack {
                                Text("\(leg.plannedArrival.map(TimeFmt.hm) ?? "–") \(leg.to)").monospacedDigit()
                                DelayText(delay: leg.effectiveArrivalDelay, threshold: th)
                            }
                            Text("\(leg.samples) Messungen von \(TimeFmt.hm(leg.firstSeen)) bis \(TimeFmt.hm(leg.lastSeen))\(leg.maxDepartureDelay.map { ", max. Abfahrtsverspätung \($0) min" } ?? "")")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        if leg.cancelled { Text("AUSFALL").bold().foregroundStyle(.red) }
                    }
                }
                if trip.missedTransfer {
                    Text(trip.effectiveArrival.map { "Anschluss verpasst: Ankunft mit \(trip.replacementLine ?? "nächster Fahrt") um \(TimeFmt.hm($0)), \(F.minutes(trip.passengerDelay)) gegenüber Plan." }
                         ?? "Anschluss verpasst, keine Ersatzfahrt im Log gefunden.")
                        .foregroundStyle(.red)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
