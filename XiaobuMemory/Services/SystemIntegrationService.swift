import Foundation
import EventKit
import Contacts

/// 系统生态联动服务：一键将识别到的日程/待办写入 iOS 日历或提醒事项，联系人写入通讯录
@MainActor
final class SystemIntegrationService {
    static let shared = SystemIntegrationService()

    private let eventStore = EKEventStore()
    private let contactStore = CNContactStore()

    private init() {}

    func addCalendarEvent(from schedule: SchedulePayload) async throws {
        let granted = try await eventStore.requestFullAccessToEvents()
        guard granted else {
            throw IntegrationError.permissionDenied("日历")
        }

        let event = EKEvent(eventStore: eventStore)
        event.title = schedule.eventTitle
        event.startDate = schedule.startDate
        event.endDate = schedule.endDate ?? schedule.startDate.addingTimeInterval(3600)
        event.location = schedule.location
        event.notes = schedule.notes
        event.calendar = eventStore.defaultCalendarForNewEvents
        try eventStore.save(event, span: .thisEvent)
    }

    func addReminder(title: String, dueDate: Date? = nil, notes: String? = nil) async throws {
        let granted = try await eventStore.requestFullAccessToReminders()
        guard granted else {
            throw IntegrationError.permissionDenied("提醒事项")
        }

        let reminder = EKReminder(eventStore: eventStore)
        reminder.title = title
        reminder.notes = notes
        reminder.calendar = eventStore.defaultCalendarForNewReminders()
        if let dueDate {
            let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: dueDate)
            reminder.dueDateComponents = comps
        }
        try eventStore.save(reminder, commit: true)
    }

    func saveContact(from payload: ContactPayload) async throws {
        let granted = try await contactStore.requestAccess(for: .contacts)
        guard granted else {
            throw IntegrationError.permissionDenied("通讯录")
        }

        let contact = CNMutableContact()
        contact.givenName = payload.name
        if let org = payload.organization {
            contact.organizationName = org
        }
        if let phone = payload.phone {
            contact.phoneNumbers = [CNLabeledValue(label: CNLabelPhoneNumberMobile, value: CNPhoneNumber(stringValue: phone))]
        }
        if let email = payload.email {
            contact.emailAddresses = [CNLabeledValue(label: CNLabelWork, value: email as NSString)]
        }

        let saveRequest = CNSaveRequest()
        saveRequest.add(contact, toContainerWithIdentifier: nil)
        try contactStore.execute(saveRequest)
    }
}

enum IntegrationError: LocalizedError {
    case permissionDenied(String)

    var errorDescription: String? {
        switch self {
        case .permissionDenied(let name):
            return "未获得「\(name)」写入权限，请在系统设置中开启后重试。"
        }
    }
}
