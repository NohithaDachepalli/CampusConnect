import { LightningElement, api, wire, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { refreshApex } from '@salesforce/apex';
import { subscribe, unsubscribe, MessageContext } from 'lightning/messageService';
import DRIVE_FILTER_CHANNEL from '@salesforce/messageChannel/DriveFilterChannel__c';
import getEligibleStudents from '@salesforce/apex/DriveBoardController.getEligibleStudents';
import shortlistStudents from '@salesforce/apex/DriveBoardController.shortlistStudents';

export default class DriveBoard extends LightningElement {
    @api recordId;

    @track allStudents = [];
    @track selectedIds = [];
    isLoading = true;
    errorMessage;

    filterProgramme = 'All';
    filterMinCgpa = 0;

    wiredStudentsResult;
    subscription = null;

    @wire(MessageContext)
    messageContext;

    connectedCallback() {
        this.subscribeToFilterChannel();
    }

    disconnectedCallback() {
        if (this.subscription) {
            unsubscribe(this.subscription);
            this.subscription = null;
        }
    }

    subscribeToFilterChannel() {
        if (!this.subscription) {
            this.subscription = subscribe(
                this.messageContext,
                DRIVE_FILTER_CHANNEL,
                (message) => this.handleFilterMessage(message)
            );
        }
    }

    handleFilterMessage(message) {
        this.filterProgramme = message?.programme || 'All';
        this.filterMinCgpa = message?.minCgpa != null ? Number(message.minCgpa) : 0;
    }

    @wire(getEligibleStudents, { driveId: '$recordId' })
    wiredEligibleStudents(result) {
        this.wiredStudentsResult = result;
        this.isLoading = false;

        if (result.data) {
            this.allStudents = result.data;
            this.errorMessage = undefined;
        } else if (result.error) {
            this.allStudents = [];
            this.errorMessage = this.reduceError(result.error);
        }
    }

    get filteredStudents() {
        return this.allStudents.filter((stu) => {
            const matchesProg =
                this.filterProgramme === 'All' ||
                (stu.programmeName && stu.programmeName.toLowerCase().includes(this.filterProgramme.toLowerCase()));
            const matchesCgpa = Number(stu.cgpa || 0) >= this.filterMinCgpa;
            return matchesProg && matchesCgpa;
        });
    }

    get decoratedStudents() {
        const selectedSet = new Set(this.selectedIds);
        return this.filteredStudents.map((stu) => ({
            ...stu,
            isSelected: selectedSet.has(stu.contactId)
        }));
    }

    get hasStudents() {
        return !this.isLoading && !this.errorMessage && this.filteredStudents.length > 0;
    }

    get isEmpty() {
        return !this.isLoading && !this.errorMessage && this.filteredStudents.length === 0;
    }

    get hasActiveFilter() {
        return this.filterProgramme !== 'All' || this.filterMinCgpa > 0;
    }

    get shortlistButtonLabel() {
        return this.selectedIds.length > 0
            ? `Shortlist Selected (${this.selectedIds.length})`
            : 'Shortlist Selected';
    }

    get isShortlistDisabled() {
        return this.isLoading || this.selectedIds.length === 0;
    }

    handleShortlistToggle(event) {
        const { contactId, selected } = event.detail;
        const nextSet = new Set(this.selectedIds);
        if (selected) {
            nextSet.add(contactId);
        } else {
            nextSet.delete(contactId);
        }
        this.selectedIds = Array.from(nextSet);
    }

    async handleBulkShortlist() {
        if (this.selectedIds.length === 0) return;

        this.isLoading = true;
        try {
            const count = await shortlistStudents({
                driveId: this.recordId,
                studentIds: this.selectedIds
            });

            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Students Shortlisted',
                    message: `${count} student(s) successfully shortlisted for this drive.`,
                    variant: 'success'
                })
            );

            this.selectedIds = [];
            await refreshApex(this.wiredStudentsResult);
        } catch (error) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Shortlist Failed',
                    message: this.reduceError(error),
                    variant: 'error'
                })
            );
        } finally {
            this.isLoading = false;
        }
    }

    reduceError(error) {
        if (Array.isArray(error?.body)) {
            return error.body.map((e) => e.message).join(', ');
        }
        return error?.body?.message || error?.message || 'Unknown error occurred.';
    }
}