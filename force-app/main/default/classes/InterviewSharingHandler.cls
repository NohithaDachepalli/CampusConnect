public without sharing class InterviewSharingHandler {

    /**
     * Handles sharing Application__c records with assigned Interviewers
     * on Interview__c insert, update, delete, and undelete.
     */
    public static void handleInterviewSharing(
        List<Interview__c> newList,
        Map<Id, Interview__c> oldMap,
        Boolean isDelete
    ) {
        Set<Id> affectedAppIds = new Set<Id>();

        // 1. Collect all Application__c IDs where Interviewer__c was set, changed, or deleted
        if (isDelete && oldMap != null) {
            for (Interview__c oldInt : oldMap.values()) {
                if (oldInt.Application__c != null && oldInt.Interviewer__c != null) {
                    affectedAppIds.add(oldInt.Application__c);
                }
            }
        } else if (newList != null) {
            for (Interview__c newInt : newList) {
                Interview__c oldInt = (oldMap != null) ? oldMap.get(newInt.Id) : null;

                // Insert or Undelete with an Interviewer assigned
                if (oldInt == null) {
                    if (newInt.Application__c != null && newInt.Interviewer__c != null) {
                        affectedAppIds.add(newInt.Application__c);
                    }
                } 
                // Update: Interviewer__c changed (A -> B, null -> A, or A -> null)
                else if (newInt.Interviewer__c != oldInt.Interviewer__c) {
                    if (newInt.Application__c != null) {
                        affectedAppIds.add(newInt.Application__c);
                    }
                    if (oldInt.Application__c != null) {
                        affectedAppIds.add(oldInt.Application__c);
                    }
                }
            }
        }

        if (affectedAppIds.isEmpty()) {
            return;
        }

        // 2. Query ALL active Interview__c records on affected Applications to determine
        //    the exact set of (ApplicationId -> Set of valid Interviewer UserIds).
        //    This prevents premature removal if an interviewer is assigned to two rounds
        //    on the same Application.
        Map<Id, Set<Id>> appToActiveInterviewers = new Map<Id, Set<Id>>();
        for (Id appId : affectedAppIds) {
            appToActiveInterviewers.put(appId, new Set<Id>());
        }

        for (Interview__c activeInt : [
            SELECT Id, Application__c, Interviewer__c
            FROM Interview__c
            WHERE Application__c IN :affectedAppIds
              AND Interviewer__c != null
        ]) {
            appToActiveInterviewers.get(activeInt.Application__c).add(activeInt.Interviewer__c);
        }

        // 3. Query existing Apex Managed Shares strictly for RowCause = Assigned_Interviewer__c
        //    (Other sharing reasons, manual shares, and sharing rules are untouched)
        List<Application__Share> existingShares = [
            SELECT Id, ParentId, UserOrGroupId, AccessLevel, RowCause
            FROM Application__Share
            WHERE ParentId IN :affectedAppIds
              AND RowCause = :Schema.Application__Share.RowCause.Assigned_Interviewer__c
        ];

        Map<String, Application__Share> existingShareMap = new Map<String, Application__Share>();
        List<Application__Share> sharesToDelete = new List<Application__Share>();

        for (Application__Share share : existingShares) {
            Set<Id> validUsers = appToActiveInterviewers.get(share.ParentId);
            if (validUsers == null || !validUsers.contains(share.UserOrGroupId)) {
                // Interviewer was removed or replaced -> revoke this Apex share
                sharesToDelete.add(share);
            } else {
                String key = share.ParentId + '_' + share.UserOrGroupId;
                existingShareMap.put(key, share);
            }
        }

        // 4. Build new Read-Only Application__Share records for newly assigned interviewers
        List<Application__Share> sharesToInsert = new List<Application__Share>();

        // Exclude record owners (Salesforce throws an error if you try to share a record with its own OwnerId)
        Map<Id, Application__c> appOwnerMap = new Map<Id, Application__c>([
            SELECT Id, OwnerId
            FROM Application__c
            WHERE Id IN :affectedAppIds
        ]);

        for (Id appId : appToActiveInterviewers.keySet()) {
            Id ownerId = appOwnerMap.containsKey(appId) ? appOwnerMap.get(appId).OwnerId : null;

            for (Id interviewerId : appToActiveInterviewers.get(appId)) {
                if (interviewerId == ownerId) {
                    continue;
                }
                String key = appId + '_' + interviewerId;
                if (!existingShareMap.containsKey(key)) {
                    Application__Share newShare = new Application__Share();
                    newShare.ParentId = appId;
                    newShare.UserOrGroupId = interviewerId;
                    newShare.AccessLevel = 'Read';
                    newShare.RowCause = Schema.Application__Share.RowCause.Assigned_Interviewer__c;
                    sharesToInsert.add(newShare);
                }
            }
        }

        // 5. Commit DML operations safely
        if (!sharesToDelete.isEmpty()) {
            Database.delete(sharesToDelete, false);
        }
        if (!sharesToInsert.isEmpty()) {
            Database.insert(sharesToInsert, false);
        }
    }
}