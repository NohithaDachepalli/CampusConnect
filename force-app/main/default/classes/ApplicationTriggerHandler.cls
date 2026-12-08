public with sharing class ApplicationTriggerHandler {
    private static Set<Id> processedIds = new Set<Id>();
    private static final Set<String> SEAT_CONSUMING_STATUSES = new Set<String>{ 'Offered', 'Accepted', 'Enrolled' };

    public void run() {
        if (Trigger.isBefore && (Trigger.isInsert || Trigger.isUpdate)) {
            enforceSeatQuotaLimits(
                (List<Application__c>) Trigger.new,
                (Map<Id, Application__c>) Trigger.oldMap
            );
        }
    }

    private void enforceSeatQuotaLimits(List<Application__c> newList, Map<Id, Application__c> oldMap) {
        List<Application__c> candidates = new List<Application__c>();
        Set<Id> programmeIds = new Set<Id>();
        Set<Id> updatingAppIds = new Set<Id>();

        for (Application__c app : newList) {
            if (app.Id != null && processedIds.contains(app.Id)) {
                continue;
            }
            Boolean isNowConsuming = SEAT_CONSUMING_STATUSES.contains(app.Status__c);
            Boolean wasConsuming = (oldMap != null && oldMap.containsKey(app.Id))
                ? SEAT_CONSUMING_STATUSES.contains(oldMap.get(app.Id).Status__c)
                : false;

            if (isNowConsuming && !wasConsuming && app.Programme__c != null && String.isNotBlank(app.Quota__c)) {
                candidates.add(app);
                programmeIds.add(app.Programme__c);
                if (app.Id != null) {
                    updatingAppIds.add(app.Id);
                    processedIds.add(app.Id);
                }
            }
        }

        if (candidates.isEmpty()) return;

        Map<Id, Programme__c> progMap = new Map<Id, Programme__c>([
            SELECT Id, Merit_Seats__c, Management_Seats__c, International_Seats__c
            FROM Programme__c
            WHERE Id IN :programmeIds
        ]);

        Map<String, Integer> usedSeatsMap = new Map<String, Integer>();
        for (AggregateResult ar : [
            SELECT Programme__c progId, Quota__c quota, COUNT(Id) cnt
            FROM Application__c
            WHERE Programme__c IN :programmeIds
              AND Status__c IN :SEAT_CONSUMING_STATUSES
              AND Id NOT IN :updatingAppIds
            GROUP BY Programme__c, Quota__c
        ]) {
            String key = (Id) ar.get('progId') + ':' + (String) ar.get('quota');
            usedSeatsMap.put(key, (Integer) ar.get('cnt'));
        }

        for (Application__c app : candidates) {
            Programme__c prog = progMap.get(app.Programme__c);
            if (prog == null) continue;

            Integer maxSeats = getMaxSeatsForQuota(prog, app.Quota__c);
            String key = app.Programme__c + ':' + app.Quota__c;
            Integer currentUsed = usedSeatsMap.containsKey(key) ? usedSeatsMap.get(key) : 0;

            if (currentUsed + 1 > maxSeats) {
                app.addError('No ' + app.Quota__c + ' seats left in this programme.');
            } else {
                usedSeatsMap.put(key, currentUsed + 1);
            }
        }
    }

    private Integer getMaxSeatsForQuota(Programme__c prog, String quota) {
        if (quota == 'Merit') return prog.Merit_Seats__c != null ? Integer.valueOf(prog.Merit_Seats__c) : 0;
        if (quota == 'Management') return prog.Management_Seats__c != null ? Integer.valueOf(prog.Management_Seats__c) : 0;
        if (quota == 'International') return prog.International_Seats__c != null ? Integer.valueOf(prog.International_Seats__c) : 0;
        return 0;
    }

    @TestVisible
    private static void resetRecursionGuard() {
        processedIds.clear();
    }
}