trigger InterviewSharingTrigger on Interview__c (
    after insert,
    after update,
    after delete,
    after undelete
) {
    if (Trigger.isAfter) {
        if (Trigger.isDelete) {
            InterviewSharingHandler.handleInterviewSharing(null, Trigger.oldMap, true);
        } else {
            InterviewSharingHandler.handleInterviewSharing(Trigger.new, Trigger.oldMap, false);
        }
    }
}