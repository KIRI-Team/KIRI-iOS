import SwiftUI

/// 기존 일정의 날짜·시간·초대 대상자를 수정합니다.
/// API: PATCH /api/v1/schedules/{scheduleId}
struct ScheduleEditSheet: View {
    let scheduleId: Int
    let initialDate: String
    let initialTime: String
    let missionStartDate: Date?
    let missionEndDate: Date?
    let onUpdated: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var date: Date
    @State private var time: Date
    @State private var members: [FamilyMemberInfoResult] = []
    @State private var selectedMemberIds: Set<Int> = []
    @State private var isLoadingMembers = false
    @State private var isSubmitting = false
    @State private var errorMessage: String?

    private var earliestSelectableDate: Date {
        let today = Calendar.current.startOfDay(for: Date())
        guard let missionStartDate else { return today }
        return max(today, Calendar.current.startOfDay(for: missionStartDate))
    }

    private var latestSelectableDate: Date {
        missionEndDate.map { Calendar.current.startOfDay(for: $0) } ?? Date.distantFuture
    }

    init(scheduleId: Int, initialDate: String, initialTime: String, missionStartDate: Date? = nil, missionEndDate: Date? = nil, onUpdated: @escaping () -> Void) {
        self.scheduleId = scheduleId
        self.initialDate = initialDate
        self.initialTime = initialTime
        self.missionStartDate = missionStartDate
        self.missionEndDate = missionEndDate
        self.onUpdated = onUpdated
        let dateFormatter = DateFormatter(); dateFormatter.dateFormat = "yyyy-MM-dd"
        let timeFormatter = DateFormatter(); timeFormatter.dateFormat = "HH:mm"
        _date = State(initialValue: dateFormatter.date(from: initialDate) ?? Date())
        _time = State(initialValue: timeFormatter.date(from: initialTime) ?? Date())
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("약속 시간") {
                    DatePicker("날짜", selection: $date, in: earliestSelectableDate...latestSelectableDate, displayedComponents: .date)
                    DatePicker("시간", selection: $time, displayedComponents: .hourAndMinute)
                    if let missionStartDate, let missionEndDate {
                        Text("행사 운영기간: \(dateString(missionStartDate)) ~ \(dateString(missionEndDate))")
                            .font(.caption)
                            .foregroundStyle(KIRIColor.Text.secondary)
                    }
                }
                Section("초대할 가족") {
                    if isLoadingMembers { ProgressView("가족 구성원을 불러오는 중") }
                    else {
                        ForEach(members) { member in
                            Button {
                                if selectedMemberIds.contains(member.memberId) { selectedMemberIds.remove(member.memberId) }
                                else { selectedMemberIds.insert(member.memberId) }
                            } label: {
                                HStack {
                                    Text(member.nickname)
                                    if let role = member.familyRole { Text(role).foregroundStyle(KIRIColor.Text.tertiary) }
                                    Spacer()
                                    Image(systemName: selectedMemberIds.contains(member.memberId) ? "checkmark.circle.fill" : "circle")
                                }
                            }.foregroundStyle(KIRIColor.Text.primary)
                        }
                    }
                }
                if let errorMessage { Text(errorMessage).foregroundStyle(.red) }
                Section {
                    Button { Task { await submit() } } label: {
                        HStack { Spacer(); if isSubmitting { ProgressView() } else { Text("수정 저장") }; Spacer() }
                    }.disabled(isSubmitting || isLoadingMembers || selectedMemberIds.isEmpty)
                }
            }
            .navigationTitle("일정 수정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } } }
        }
        .task { await loadMembers() }
    }

    private func loadMembers() async {
        guard !isLoadingMembers else { return }
        isLoadingMembers = true; defer { isLoadingMembers = false }
        do {
            let session = AppSessionStore()
            guard let familyId = session.familyId else {
                throw AuthServiceError.missingStoredSession
            }
            let result = try await AuthService.shared.familyInfo(familyId: familyId)
            let currentMemberId = try? AuthService.shared.currentMemberId()
            members = result.members.filter { $0.memberId != currentMemberId }
        } catch { errorMessage = "가족 구성원을 불러오지 못했어요." }
    }

    private func submit() async {
        guard !isSubmitting else { return }
        guard !selectedMemberIds.isEmpty else {
            errorMessage = "초대할 가족 구성원을 한 명 이상 선택해 주세요."
            return
        }
        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: Date())
        let dateIsOutsidePeriod = date < earliestSelectableDate || date > latestSelectableDate
        let dateTime = calendar.date(
            bySettingHour: calendar.component(.hour, from: time),
            minute: calendar.component(.minute, from: time),
            second: 0,
            of: date
        ) ?? date
        guard !dateIsOutsidePeriod else {
            errorMessage = "행사 운영기간 내에서 날짜를 선택해 주세요."
            return
        }
        guard dateTime >= Date(), date >= startOfToday else {
            errorMessage = "이미 지난 시각이에요. 다른 시간을 선택해 주세요."
            return
        }
        isSubmitting = true; errorMessage = nil; defer { isSubmitting = false }
        let dateFormatter = DateFormatter(); dateFormatter.dateFormat = "yyyy-MM-dd"
        let timeFormatter = DateFormatter(); timeFormatter.dateFormat = "HH:mm"
        do {
            _ = try await AuthService.shared.updateSchedule(
                scheduleId: scheduleId,
                request: UpdateScheduleRequest(
                    scheduleDate: dateFormatter.string(from: date),
                    scheduleTime: timeFormatter.string(from: time),
                    participantMemberIds: selectedMemberIds.sorted(),
                    requestMessage: nil
                )
            )
            onUpdated(); dismiss()
        } catch {
            if case APIError.serverError(let code, let message) = error {
                switch code {
                case "SCHEDULE400_2": errorMessage = "이미 지난 시각이에요. 다른 시간을 선택해 주세요."
                case "SCHEDULE400_3": errorMessage = "행사 운영기간 내에서 날짜를 선택해 주세요."
                case "SCHEDULE400_4": errorMessage = "초대할 가족 구성원을 다시 확인해 주세요."
                case "SCHEDULE409_1": errorMessage = "현재 이 활동의 일정을 만들 수 없어요."
                case "SCHEDULE409_9": errorMessage = "종료되었거나 이용할 수 없는 미션이에요."
                default: errorMessage = message
                }
            } else {
                errorMessage = "일정을 수정하지 못했어요. 다시 시도해 주세요."
            }
        }
    }

    private func dateString(_ date: Date) -> String {
        let formatter = DateFormatter(); formatter.dateFormat = "yyyy.MM.dd"; return formatter.string(from: date)
    }
}
