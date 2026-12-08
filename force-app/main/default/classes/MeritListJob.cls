public with sharing class MeritListJob implements Queueable {
    private List<Id> programmeIds;
    private static final Set<String> SEAT_CONSUMING_STATUSES = new Set<String>{ 'Offered', 'Accepted', 'Enrolled' };
    private static final Set<String> ELIGIBLE_POOL_STATUSES = new Set<String>{ 'Submitted', 'Document Verification', 'Interview', 'Eligible', 'Waitlisted' };

    // Single-programme constructor
    public MeritListJob(Id programmeId) {
        this.programmeIds = new List<Id>();
        if (programmeId != null) {
            this.programmeIds.add(programmeId);
        }
    }

    // Multi-programme chained constructor
    public MeritListJob(List<Id> remainingProgrammeIds) {
        this.programmeIds = remainingProgrammeIds != null ? new List<Id>(remainingProgrammeIds) : new List<Id>();
    }

    public void execute(QueueableContext context) {
        if (this.programmeIds == null || this.programmeIds.isEmpty()) {
            return;
        }

        Id currentProgId = this.programmeIds.remove(0);

        List<Programme__c> progs = [
            SELECT Id, Name, Merit_Seats__c, Management_Seats__c, International_Seats__c
            FROM Programme__c
            WHERE Id = :currentProgId
            LIMIT 1
        ];

        if (!progs.isEmpty()) {
            Programme__c prog = progs[0];
            Integer offersReleased = processProgrammeMeritList(prog);

            // Publish Platform Event upon completion
            Merit_List_Published__e evt = new Merit_List_Published__e(
                Programme__c = String.valueOf(prog.Id),
                Programme_Name__c = prog.Name,
                Offers_Released__c = offersReleased
            );
            EventBus.publish(evt);
        }

        // Chain next programme in its own Queueable transaction
        if (!this.programmeIds.isEmpty() && !Test.isRunningTest()) {
            System.enqueueJob(new MeritListJob(this.programmeIds));
        }
    }

    private Integer processProgrammeMeritList(Programme__c prog) {
        // 1. Count already-occupied seats per quota
        Map<String, Integer> occupiedByQuota = new Map<String, Integer>{
            'Merit' => 0,
            'Management' => 0,
            'International' => 0
        };

        for (AggregateResult ar : [
            SELECT Quota__c quota, COUNT(Id) cnt
            FROM Application__c
            WHERE Programme__c = :prog.Id
              AND Status__c IN :SEAT_CONSUMING_STATUSES
            GROUP BY Quota__c
        ]) {
            String q = (String) ar.get('quota');
            if (occupiedByQuota.containsKey(q)) {
                occupiedByQuota.put(q, (Integer) ar.get('cnt'));
            }
        }

        Map<String, Integer> availableByQuota = new Map<String, Integer>{
            'Merit' => Math.max(0, (prog.Merit_Seats__c != null ? Integer.valueOf(prog.Merit_Seats__c) : 0) - occupiedByQuota.get('Merit')),
            'Management' => Math.max(0, (prog.Management_Seats__c != null ? Integer.valueOf(prog.Management_Seats__c) : 0) - occupiedByQuota.get('Management')),
            'International' => Math.max(0, (prog.International_Seats__c != null ? Integer.valueOf(prog.International_Seats__c) : 0) - occupiedByQuota.get('International'))
        };

        // 2. Query eligible pool sorted by Entrance_Score__c DESC, Qualifying_Exam__c DESC, CreatedDate ASC
        List<Application__c> pool = [
            SELECT Id, Quota__c, Entrance_Score__c, Qualifying_Exam__c, Status__c, Merit_Rank__c, Offer_Deadline__c
            FROM Application__c
            WHERE Programme__c = :prog.Id
              AND Status__c IN :ELIGIBLE_POOL_STATUSES
              AND Entrance_Score__c != null
            ORDER BY Entrance_Score__c DESC, Qualifying_Exam__c DESC, CreatedDate ASC
        ];

        List<Application__c> toUpdate = new List<Application__c>();
        Map<String, Integer> rankCounterByQuota = new Map<String, Integer>{
            'Merit' => 0,
            'Management' => 0,
            'International' => 0
        };
        Integer releasedCount = 0;
        Date deadline = Date.today().addDays(7);

        for (Application__c app : pool) {
            String q = String.isNotBlank(app.Quota__c) ? app.Quota__c : 'Merit';
            if (!rankCounterByQuota.containsKey(q)) {
                rankCounterByQuota.put(q, 0);
            }
            Integer nextRank = rankCounterByQuota.get(q) + 1;
            rankCounterByQuota.put(q, nextRank);
            app.Merit_Rank__c = nextRank;

            Integer seatsLeft = availableByQuota.containsKey(q) ? availableByQuota.get(q) : 0;
            if (seatsLeft > 0) {
                app.Status__c = 'Offered';
                app.Offer_Deadline__c = deadline;
                availableByQuota.put(q, seatsLeft - 1);
                releasedCount++;
            }
            toUpdate.add(app);
        }

        if (!toUpdate.isEmpty()) {
            update toUpdate;
        }
        return releasedCount;
    }
}