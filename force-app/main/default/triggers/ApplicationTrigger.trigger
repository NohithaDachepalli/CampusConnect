trigger ApplicationTrigger on Application__c (before insert, before update) {
    Trigger_Settings__c settings = Trigger_Settings__c.getInstance();
    if (settings != null && settings.Disable_Application_Trigger__c) {
        return;
    }
    new ApplicationTriggerHandler().run();
}