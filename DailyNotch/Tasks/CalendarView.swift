import SwiftUI

/// Simple month grid with prev/next navigation; taps select a day.
/// Supports two presentations:
/// - `.regular`: roomy grid used in the standalone Tasks window.
/// - `.compact`: fixed 6-row (42-cell) month grid with dimmed adjacent-month
///   days and a quick "Today" footer, sized deterministically for the notch.
struct CalendarView: View {
    enum Style {
        case regular
        case compact
    }

    @Binding var selectedDate: Date
    /// Start-of-day dates that have at least one unfinished task.
    var busyDays: Set<Date> = []
    var style: Style = .regular
    /// Optional external binding for the currently displayed month (used by the
    /// notch so collapsing can reset month browsing back to today even if the
    /// user never tapped a day).
    var externalVisibleMonth: Binding<Date>? = nil
    @State private var internalVisibleMonth: Date = Date()

    // MARK: - Compact notch metrics (shared with NotchViewModel.expandedHeight)

    static let compactWidth: CGFloat = 232
    static let compactHeaderHeight: CGFloat = 22
    static let compactHeaderGap: CGFloat = 6
    static let compactWeekdayHeight: CGFloat = 14
    static let compactWeekdayGap: CGFloat = 4
    static let compactCellHeight: CGFloat = 26
    static let compactRowGap: CGFloat = 2
    static let compactRows: Int = 6
    static let compactFooterGap: CGFloat = 6
    static let compactFooterHeight: CGFloat = 18

    static var compactHeight: CGFloat {
        let gridHeight = CGFloat(compactRows) * compactCellHeight
            + CGFloat(compactRows - 1) * compactRowGap
        return compactHeaderHeight + compactHeaderGap
            + compactWeekdayHeight + compactWeekdayGap
            + gridHeight
            + compactFooterGap + compactFooterHeight
    }

    private let cal = Calendar.current

    private var visibleMonth: Date {
        externalVisibleMonth?.wrappedValue ?? internalVisibleMonth
    }

    private func setVisibleMonth(_ date: Date) {
        if let externalVisibleMonth {
            externalVisibleMonth.wrappedValue = date
        } else {
            internalVisibleMonth = date
        }
    }

    /// Short weekday names for `.regular` (Monday-first, 3 letters to avoid
    /// Portuguese collisions like Qua/Qui, Seg/Sex).
    private let regularWeekdays: [String] = {
        let symbols = Calendar.current.shortWeekdaySymbols   // Sunday first
        return (symbols[1...] + symbols[..<1]).map {
            String($0.replacingOccurrences(of: ".", with: "").prefix(3)).capitalized
        }
    }()

    /// Single-letter weekday labels for `.compact`, respecting the user's
    /// locale `firstWeekday` (e.g., Sunday first in pt-BR/en-US).
    private var compactWeekdays: [String] {
        let symbols = cal.veryShortWeekdaySymbols            // Sunday first (index 0)
        let start = max(0, min(symbols.count - 1, cal.firstWeekday - 1))
        return Array(symbols[start...] + symbols[..<start]).map { $0.uppercased() }
    }

    private let regularCellHeight: CGFloat = 32
    private let dotSize: CGFloat = 3

    var body: some View {
        Group {
            switch style {
            case .regular: regularBody
            case .compact: compactBody
            }
        }
        .onAppear {
            if externalVisibleMonth == nil {
                internalVisibleMonth = selectedDate
            }
        }
        .onChange(of: selectedDate) { _, newDate in
            if !cal.isDate(newDate, equalTo: visibleMonth, toGranularity: .month) {
                setVisibleMonth(newDate)
            }
        }
    }

    // MARK: - Regular layout (Tasks window)

    private var regularBody: some View {
        VStack(spacing: 10) {
            HStack {
                navButton("chevron.left", size: 24) { shiftMonth(-1) }
                Spacer()
                Text(formattedMonthTitle)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                navButton("chevron.right", size: 24) { shiftMonth(1) }
            }

            HStack(spacing: 0) {
                ForEach(Array(regularWeekdays.enumerated()), id: \.offset) { _, d in
                    Text(d)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(maxWidth: .infinity)
                }
            }

            let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(Array(regularMonthCells.enumerated()), id: \.offset) { _, day in
                    if let day {
                        regularDayCell(day)
                    } else {
                        Color.clear.frame(height: regularCellHeight)
                    }
                }
            }
        }
    }

    private func regularDayCell(_ day: Date) -> some View {
        let isSelected = cal.isDate(day, inSameDayAs: selectedDate)
        let isToday = cal.isDateInToday(day)
        return Button {
            selectedDate = day
        } label: {
            VStack(spacing: 2) {
                Text("\(cal.component(.day, from: day))")
                    .font(.system(size: 12, weight: isToday ? .bold : .regular))
                    .foregroundStyle(isSelected ? .white : Theme.textPrimary)
                Circle()
                    .fill(dotColor(isToday: isToday,
                                   isBusy: busyDays.contains(cal.startOfDay(for: day)),
                                   isSelected: isSelected,
                                   inCurrentMonth: true))
                    .frame(width: dotSize, height: dotSize)
            }
            .frame(maxWidth: .infinity, minHeight: regularCellHeight)
            .background(
                Circle()
                    .fill(isSelected ? Theme.accent : .clear)
                    .frame(width: 26, height: 26)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Compact layout (Notch dashboard)

    private var compactBody: some View {
        let isShowingToday = cal.isDateInToday(selectedDate)
            && cal.isDate(visibleMonth, equalTo: Date(), toGranularity: .month)

        return VStack(spacing: 0) {
            // Header: < Month Year >
            HStack(spacing: 4) {
                navButton("chevron.left", size: Self.compactHeaderHeight) { shiftMonth(-1) }
                Spacer(minLength: 0)
                Button { jumpToToday() } label: {
                    Text(formattedMonthTitle)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                .buttonStyle(.plain)
                Spacer(minLength: 0)
                navButton("chevron.right", size: Self.compactHeaderHeight) { shiftMonth(1) }
            }
            .frame(height: Self.compactHeaderHeight)

            Spacer().frame(height: Self.compactHeaderGap)

            // Weekday initials
            HStack(spacing: 2) {
                ForEach(Array(compactWeekdays.enumerated()), id: \.offset) { _, d in
                    Text(d)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Theme.textSecondary.opacity(0.8))
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(height: Self.compactWeekdayHeight)

            Spacer().frame(height: Self.compactWeekdayGap)

            // Fixed 6×7 grid (42 cells) so month navigation never shifts panel height.
            let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)
            LazyVGrid(columns: columns, spacing: Self.compactRowGap) {
                ForEach(Array(compactMonthCells.enumerated()), id: \.offset) { _, day in
                    compactDayCell(day)
                }
            }

            Spacer().frame(height: Self.compactFooterGap)

            // Quick return to today (highlights in accent color when browsing away).
            Button { jumpToToday() } label: {
                Text(todayFooterLabel)
                    .font(.system(size: 10.5, weight: isShowingToday ? .regular : .semibold))
                    .foregroundStyle(isShowingToday ? Theme.textSecondary : Theme.accent)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .frame(height: Self.compactFooterHeight)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func compactDayCell(_ day: Date) -> some View {
        let inMonth = cal.isDate(day, equalTo: visibleMonth, toGranularity: .month)
        let isSelected = cal.isDate(day, inSameDayAs: selectedDate)
        let isToday = cal.isDateInToday(day)
        let isBusy = busyDays.contains(cal.startOfDay(for: day))

        let textColor: Color = {
            if isSelected { return .white }
            if !inMonth { return Theme.textSecondary.opacity(0.32) }
            if isToday { return Theme.accent }
            return Theme.textPrimary
        }()

        let badgeFill: Color = {
            if isSelected { return Theme.accent }
            if isToday && inMonth { return Theme.accent.opacity(0.18) }
            return .clear
        }()

        return Button {
            selectedDate = day
            if !inMonth {
                setVisibleMonth(day)
            }
        } label: {
            VStack(spacing: 1) {
                Text("\(cal.component(.day, from: day))")
                    .font(.system(size: 11.5, weight: (isToday || isSelected) ? .semibold : .regular))
                    .monospacedDigit()
                    .foregroundStyle(textColor)
                Circle()
                    .fill(dotColor(isToday: false, isBusy: isBusy, isSelected: isSelected, inCurrentMonth: inMonth))
                    .frame(width: 2.5, height: 2.5)
            }
            .frame(maxWidth: .infinity)
            .frame(height: Self.compactCellHeight)
            .background(
                Circle()
                    .fill(badgeFill)
                    .frame(width: 24, height: 24)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Shared helpers

    private var formattedMonthTitle: String {
        let raw = visibleMonth.formatted(.dateTime.month(.wide).year())
        guard let first = raw.first else { return raw }
        return String(first).uppercased() + raw.dropFirst()
    }

    private var todayFooterLabel: String {
        let dateText = Date().formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        return "\(String(localized: "Today")) · \(dateText)"
    }

    private func jumpToToday() {
        let now = Date()
        selectedDate = now
        setVisibleMonth(now)
    }

    private func dotColor(isToday: Bool, isBusy: Bool, isSelected: Bool, inCurrentMonth: Bool) -> Color {
        if isSelected { return isBusy ? .white.opacity(0.85) : .clear }
        if isToday { return Theme.accent }
        if isBusy { return inCurrentMonth ? Theme.textSecondary : Theme.textSecondary.opacity(0.35) }
        return .clear
    }

    private func navButton(_ icon: String, size: CGFloat, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.textSecondary)
                .frame(width: size, height: size)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func shiftMonth(_ delta: Int) {
        if let d = cal.date(byAdding: .month, value: delta, to: visibleMonth) {
            setVisibleMonth(d)
        }
    }

    /// Cells for `.regular` mode: visible month padded with leading nils (Monday-first).
    private var regularMonthCells: [Date?] {
        guard let interval = cal.dateInterval(of: .month, for: visibleMonth) else { return [] }
        let first = interval.start
        let daysInMonth = cal.range(of: .day, in: .month, for: visibleMonth)?.count ?? 30
        let weekday = cal.component(.weekday, from: first)   // 1=Sun…7=Sat
        let leading = (weekday + 5) % 7                       // days before the 1st (Mon=0)
        var cells: [Date?] = Array(repeating: nil, count: leading)
        for d in 0..<daysInMonth {
            cells.append(cal.date(byAdding: .day, value: d, to: first))
        }
        return cells
    }

    /// Always 42 cells (6 weeks) anchored to `cal.firstWeekday`, including dimmed
    /// leading/trailing dates from adjacent months.
    private var compactMonthCells: [Date] {
        guard let interval = cal.dateInterval(of: .month, for: visibleMonth) else { return [] }
        let first = cal.startOfDay(for: interval.start)
        let weekday = cal.component(.weekday, from: first)   // 1=Sun…7=Sat
        let leading = (weekday - cal.firstWeekday + 7) % 7
        guard let gridStart = cal.date(byAdding: .day, value: -leading, to: first) else { return [] }
        return (0..<(Self.compactRows * 7)).compactMap { offset in
            cal.date(byAdding: .day, value: offset, to: gridStart)
        }
    }
}
