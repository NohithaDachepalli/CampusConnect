public with sharing class DriveBoardController {
    public class EligibleStudentWrapper {
        @AuraEnabled public Id contactId { get; set; }
        @AuraEnabled public String name { get; set; }
        @AuraEnabled public String email { get; set; }
        @AuraEnabled public Id programmeId { get; set; }
        @AuraEnabled public String programmeName { get; set; }
        @AuraEnabled public Decimal cgpa { get; set; }
        @AuraEnabled public Integer backlogs { get; set; }
        @AuraEnabled public Boolean isShortlisted { get; set; }
        @AuraEnabled public String badgeVariant { get; set; }
    }

    @AuraEnabled(cacheable=true)
    public static List<EligibleStudentWrapper> getEligibleStudents(Id driveId) {
        if (driveId == null) {
            return new List<EligibleStudentWrapper>();
        }

        Placement_Drive__c drive = [
            SELECT Id, Name, Campus__c, Minimum_CGPA__c, Maximum_Active_Backlogs__c, Status__c
            FROM Placement_Drive__c
            WHERE Id = :driveId
            WITH USER_MODE
            LIMIT 1
        ];

        // Query student Contacts with their enrolled Programme if lookup exists
        Map<String, Schema.SObjectField> contactFields = Schema.SObjectType.Contact.fields.getMap();
        String progLookupField = null;
        for (String candidate : new List<String>{ 'programme__c', 'enrolled_programme__c', 'program__c' }) {
            if (contactFields.containsKey(candidate) && contactFields.get(candidate).getDescribe().isAccessible()) {
                progLookupField = contactFields.get(candidate).getDescribe().getName();
                break;
            }
        }

        String progSelect = (progLookupField != null)
            ? ', ' + progLookupField + ', ' + progLookupField.replace('__c', '__r.Name') + ', ' + progLookupField.replace('__c', '__r.Programme_Code__c') + ', ' + progLookupField.replace('__c', '__r.Degree__c')
            : '';

        String contactSoql =
            'SELECT Id, Name, Email, CGPA__c, Active_Backlogs__c' + progSelect +
            ' FROM Contact WHERE CGPA__c != null WITH USER_MODE ORDER BY CGPA__c DESC LIMIT 200';

        List<Contact> candidates = Database.query(contactSoql);

        // Fetch already shortlisted Contacts for this Drive
        Set<Id> shortlistedContactIds = getExistingShortlistedContactIds(driveId);

        List<EligibleStudentWrapper> results = new List<EligibleStudentWrapper>();
        for (Contact student : candidates) {
            Programme__c prog = new Programme__c(Name = 'General');
            if (progLookupField != null && student.get(progLookupField) != null) {
                SObject progObj = student.getSObject(progLookupField.replace('__c', '__r'));
                if (progObj != null) {
                    prog = (Programme__c) progObj;
                }
            }

            // Evaluate using US-15 EligibilityEngine
            EligibilityContext ctx = new EligibilityContext(student, drive, prog);
            EligibilityResult evalRes = EligibilityEngine.evaluate('Placement', ctx);

            if (evalRes != null && evalRes.isEligible) {
                EligibleStudentWrapper wrap = new EligibleStudentWrapper();
                wrap.contactId = student.Id;
                wrap.name = student.Name;
                wrap.email = student.Email;
                wrap.programmeId = prog.Id;
                wrap.programmeName = String.isNotBlank(prog.Name) ? prog.Name : 'B.Tech';
                wrap.cgpa = student.CGPA__c != null ? student.CGPA__c.setScale(2) : 0;
                wrap.backlogs = student.Active_Backlogs__c != null ? Integer.valueOf(student.Active_Backlogs__c) : 0;
                wrap.isShortlisted = shortlistedContactIds.contains(student.Id);
                wrap.badgeVariant = getBadgeVariant(wrap.cgpa);
                results.add(wrap);
            }
        }

        return results;
    }

    @AuraEnabled
    public static Integer shortlistStudents(Id driveId, List<Id> studentIds) {
        if (driveId == null || studentIds == null || studentIds.isEmpty()) {
            throw new AuraHandledException('Please select at least one eligible student to shortlist.');
        }

        String appObjName = resolveDriveApplicationObjectName();
        if (String.isBlank(appObjName)) {
            throw new AuraHandledException('Drive Application custom object was not found in this org.');
        }

        Schema.SObjectType appType = Schema.getGlobalDescribe().get(appObjName);
        Map<String, Schema.SObjectField> fields = appType.getDescribe().fields.getMap();

        String driveField = findLookupField(fields, 'Placement_Drive__c');
        String studentField = findLookupField(fields, 'Contact');
        String statusField = fields.containsKey('status__c') ? fields.get('status__c').getDescribe().getName() : null;

        if (driveField == null || studentField == null) {
            throw new AuraHandledException('Required lookups to Placement Drive and Contact are missing on ' + appObjName);
        }

        // Query existing Drive Applications for this drive & selected students to upsert cleanly
        Set<Id> targetStudentSet = new Set<Id>(studentIds);
        String existingSoql =
            'SELECT Id, ' + studentField +
            ' FROM ' + appObjName +
            ' WHERE ' + driveField + ' = :driveId AND ' + studentField + ' IN :targetStudentSet WITH USER_MODE';

        Map<Id, SObject> existingByStudent = new Map<Id, SObject>();
        for (SObject rec : Database.query(existingSoql)) {
            existingByStudent.put((Id) rec.get(studentField), rec);
        }

        List<SObject> toInsert = new List<SObject>();
        List<SObject> toUpdate = new List<SObject>();

        for (Id stuId : targetStudentSet) {
            if (existingByStudent.containsKey(stuId)) {
                SObject existingRec = existingByStudent.get(stuId);
                if (statusField != null && fields.get(statusField).getDescribe().isUpdateable()) {
                    existingRec.put(statusField, 'Shortlisted');
                    toUpdate.add(existingRec);
                }
            } else {
                SObject newRec = appType.newSObject();
                newRec.put(driveField, driveId);
                newRec.put(studentField, stuId);
                if (statusField != null && fields.get(statusField).getDescribe().isCreateable()) {
                    newRec.put(statusField, 'Shortlisted');
                }
                toInsert.add(newRec);
            }
        }

        if (!toInsert.isEmpty()) {
            Database.insert(toInsert, AccessLevel.USER_MODE);
        }
        if (!toUpdate.isEmpty()) {
            Database.update(toUpdate, AccessLevel.USER_MODE);
        }

        return toInsert.size() + toUpdate.size();
    }

    private static String getBadgeVariant(Decimal cgpa) {
        if (cgpa >= 8.0) return 'green';
        if (cgpa >= 6.5) return 'amber';
        return 'grey';
    }

    private static Set<Id> getExistingShortlistedContactIds(Id driveId) {
        Set<Id> ids = new Set<Id>();
        String appObjName = resolveDriveApplicationObjectName();
        if (String.isBlank(appObjName)) return ids;

        Map<String, Schema.SObjectField> fields = Schema.getGlobalDescribe().get(appObjName).getDescribe().fields.getMap();
        String driveField = findLookupField(fields, 'Placement_Drive__c');
        String studentField = findLookupField(fields, 'Contact');
        if (driveField == null || studentField == null) return ids;

        String soql = 'SELECT ' + studentField + ' FROM ' + appObjName + ' WHERE ' + driveField + ' = :driveId WITH USER_MODE';
        for (SObject row : Database.query(soql)) {
            Id cid = (Id) row.get(studentField);
            if (cid != null) ids.add(cid);
        }
        return ids;
    }

    private static String resolveDriveApplicationObjectName() {
        Map<String, Schema.SObjectType> gd = Schema.getGlobalDescribe();
        for (String candidate : new List<String>{
            'Drive_Application__c',
            'Placement_Application__c',
            'Job_Application__c',
            'Drive_Registration__c'
        }) {
            if (gd.containsKey(candidate)) {
                return gd.get(candidate).getDescribe().getName();
            }
        }
        return null;
    }

    private static String findLookupField(Map<String, Schema.SObjectField> fields, String targetObject) {
        for (Schema.SObjectField f : fields.values()) {
            Schema.DescribeFieldResult dfr = f.getDescribe();
            if (dfr.getType() == Schema.DisplayType.REFERENCE) {
                for (Schema.SObjectType ref : dfr.getReferenceTo()) {
                    if (ref.getDescribe().getName() == targetObject) {
                        return dfr.getName();
                    }
                }
            }
        }
        return null;
    }
}