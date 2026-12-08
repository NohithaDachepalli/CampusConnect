// Controller supporting both Single Record Quick Action and List View Multi-Select
public with sharing class MeritListController {
    @AuraEnabled
    public static Id enqueueForProgramme(Id programmeId) {
        if (programmeId == null) {
            throw new AuraHandledException('Programme ID is required.');
        }
        return System.enqueueJob(new MeritListJob(programmeId));
    }

    @AuraEnabled
    public static Id enqueueForAllProgrammes(List<Id> programmeIds) {
        List<Id> targetIds = new List<Id>();
        if (programmeIds != null && !programmeIds.isEmpty()) {
            targetIds.addAll(programmeIds);
        } else {
            for (Programme__c p : [SELECT Id FROM Programme__c ORDER BY Name ASC]) {
                targetIds.add(p.Id);
            }
        }
        if (targetIds.isEmpty()) {
            throw new AuraHandledException('No programmes found to generate merit lists.');
        }
        return System.enqueueJob(new MeritListJob(targetIds));
    }
}