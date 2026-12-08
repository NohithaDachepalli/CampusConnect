trigger MeritListPublishedTrigger on Merit_List_Published__e (after insert) {
    // 1. Fetch the Custom Notification Type ID
    List<CustomNotificationType> notifTypes = [
        SELECT Id
        FROM CustomNotificationType
        WHERE DeveloperName = 'Merit_List_Alert'
        LIMIT 1
    ];

    // 2. Fetch the Admissions Head (or active System Administrator)
    List<User> recipients = [
        SELECT Id, Email, FirstName
        FROM User
        WHERE IsActive = true
          AND (Title LIKE '%Admissions Head%' OR Profile.Name = 'System Administrator')
        ORDER BY CreatedDate ASC
        LIMIT 1
    ];

    if (recipients.isEmpty()) {
        return;
    }

    User admissionsHead = recipients[0];
    List<Messaging.SingleEmailMessage> emailList = new List<Messaging.SingleEmailMessage>();

    for (Merit_List_Published__e evt : Trigger.New) {
        String progName = String.isNotBlank(evt.Programme_Name__c) ? evt.Programme_Name__c : 'Programme';
        Integer offers = evt.Offers_Released__c != null ? Integer.valueOf(evt.Offers_Released__c) : 0;

        // 3. Send Custom Bell Notification
        if (!notifTypes.isEmpty() && String.isNotBlank(evt.Programme__c)) {
            Messaging.CustomNotification notification = new Messaging.CustomNotification();
            notification.setNotificationTypeId(notifTypes[0].Id);
            notification.setTitle('Merit List Published: ' + progName);
            notification.setBody(offers + ' offers have been released for ' + progName + '.');
            notification.setTargetId(evt.Programme__c);
            notification.send(new Set<String>{ admissionsHead.Id });
        }

        // 4. Build Email Notification
        if (String.isNotBlank(admissionsHead.Email)) {
            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            mail.setToAddresses(new List<String>{ admissionsHead.Email });
            mail.setSubject('Merit List Published: ' + progName);
            mail.setPlainTextBody(
                'Hello ' + (String.isNotBlank(admissionsHead.FirstName) ? admissionsHead.FirstName : 'Admissions Head') + ',\n\n' +
                offers + ' offers have been released for ' + progName + '.\n\n' +
                'Regards,\nCampusConnect Admissions System'
            );
            emailList.add(mail);
        }
    }

    if (!emailList.isEmpty() && !Test.isRunningTest()) {
        Messaging.sendEmail(emailList);
    }
}