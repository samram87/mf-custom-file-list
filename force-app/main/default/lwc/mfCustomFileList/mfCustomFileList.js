/**
 * @description Configurable Files related list for Lightning Record Pages.
 * @author      Samuel Ramirez <sam@sramirez.net>
 *              MiaForce LLC
 */
import { LightningElement, api, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import { NavigationMixin } from 'lightning/navigation';
import getFileListForRecord from '@salesforce/apex/MF_CustomFileListController.getFileListForRecord';
import {
    buildRenditionPreviewUrl,
    getPreviewRendition
} from './mfPreviewUrls';

const COLUMN_WIDTHS = {
    title: 340,
    fileType: 72,
    contentSizeLabel: 72,
    createdDate: 96,
    createdDateLabel: 96,
    ownerName: 120
};

export default class MfCustomFileList extends NavigationMixin(LightningElement) {
    @api recordId;

    columns = [];
    files = [];
    config;
    resolvedObjectApiName;
    resolvedRecordTypeDeveloperName;

    isLoading = true;
    errorMessage;
    wiredFileListResult;
    selectedPreviewFile;
    pdfPreviewPages = [];
    pendingPdfPreviewPage;
    nextPdfPage = 0;
    pdfPreviewComplete = false;
    pdfPreviewFailed = false;
    previewContentIdMode = 'version';
    isPreviewLoading = false;
    previewImageLoaded = false;
    showSearch = false;
    searchTerm = '';
    createdDateFrom = '';
    createdDateTo = '';

    get hasActiveFilters() {
        return Boolean(
            this.searchTerm?.trim() ||
                this.createdDateFrom ||
                this.createdDateTo
        );
    }

    get headerTitle() {
        const title = this.config?.sectionTitle || 'Files';
        const totalCount = this.files.length;
        const visibleCount = this.displayedFiles.length;

        if (totalCount > 0) {
            if (this.hasActiveFilters) {
                return `${title} (${visibleCount} of ${totalCount})`;
            }
            return `${title} (${totalCount})`;
        }
        return title;
    }

    get hasConfig() {
        return Boolean(this.config);
    }

    get hasFiles() {
        return this.files.length > 0;
    }

    get displayedFiles() {
        let results = this.files;
        const term = this.searchTerm?.trim().toLowerCase();

        if (term) {
            results = results.filter((file) => this.fileMatchesSearch(file, term));
        }

        if (this.createdDateFrom || this.createdDateTo) {
            results = results.filter((file) =>
                this.fileMatchesDateRange(
                    file,
                    this.createdDateFrom,
                    this.createdDateTo
                )
            );
        }

        return results;
    }

    get hasDisplayedFiles() {
        return this.displayedFiles.length > 0;
    }

    get showNoSearchResults() {
        return (
            this.hasFiles &&
            this.hasActiveFilters &&
            !this.hasDisplayedFiles &&
            !this.isLoading
        );
    }

    get filterButtonVariant() {
        return this.showSearch || this.hasActiveFilters ? 'brand' : 'border-filled';
    }

    get filterButtonTitle() {
        return this.showSearch ? 'Hide filters' : 'Filter files';
    }

    get allowPreview() {
        return this.config?.allowPreview === true;
    }

    get showEmptyState() {
        return this.hasConfig && !this.hasFiles && !this.isLoading && !this.errorMessage;
    }

    get showNoConfigState() {
        return !this.hasConfig && !this.isLoading && !this.errorMessage;
    }

    get showUploadAction() {
        return this.config?.allowUpload === true;
    }

    get tableAreaClass() {
        return this.allowPreview
            ? 'related-list-table-area related-list-table-area_split'
            : 'related-list-table-area related-list-table-area_full';
    }

    get showPreviewPanel() {
        return this.allowPreview && this.hasFiles;
    }

    get showPreviewImageLoading() {
        return Boolean(
            this.selectedPreviewFile?.isImage &&
                this.isPreviewLoading &&
                !this.previewImageLoaded
        );
    }

    get showPreviewImage() {
        return Boolean(
            this.selectedPreviewFile?.isImage &&
                this.selectedPreviewFile?.imagePreviewUrl &&
                this.previewImageLoaded
        );
    }

    get showPreviewPdfLoading() {
        return Boolean(this.selectedPreviewFile?.isPdf && this.pendingPdfPreviewPage);
    }

    get showPreviewPdfContainer() {
        return Boolean(
            this.selectedPreviewFile?.isPdf &&
                !this.showPreviewPdfError &&
                (this.pdfPreviewPages.length > 0 || this.pendingPdfPreviewPage)
        );
    }

    get showPreviewPdf() {
        return this.showPreviewPdfContainer;
    }

    get showPreviewPdfError() {
        return Boolean(
            this.selectedPreviewFile?.isPdf &&
                this.pdfPreviewFailed &&
                this.pdfPreviewPages.length === 0
        );
    }

    get previewImageUrl() {
        return this.selectedPreviewFile?.imagePreviewUrl;
    }

    get showPreviewImageContainer() {
        return Boolean(this.selectedPreviewFile?.isImage && this.previewImageUrl);
    }

    get previewImageClass() {
        return this.previewImageLoaded
            ? 'related-list-preview-image'
            : 'related-list-preview-image related-list-preview-image_hidden';
    }

    get previewFileTitle() {
        return this.selectedPreviewFile?.title || 'File preview';
    }

    get showPreviewPlaceholder() {
        return Boolean(
            this.selectedPreviewFile &&
                !this.showPreviewImage &&
                !this.showPreviewImageLoading &&
                !this.showPreviewPdf &&
                !this.showPreviewPdfLoading &&
                !this.showPreviewPdfError
        );
    }

    get showPreviewEmptyState() {
        return this.allowPreview && this.hasFiles && !this.selectedPreviewFile;
    }

    get previewPlaceholderMessage() {
        if (!this.selectedPreviewFile) {
            return '';
        }

        return `"${this.selectedPreviewFile.title}" cannot be previewed here. Use View Record to open the file.`;
    }

    get previewPdfErrorMessage() {
        return 'Preview is unavailable for this PDF. Use View Record to open the file.';
    }

    get rowActions() {
        const actions = [
            { label: 'View Record', name: 'view_record' },
            { label: 'Download', name: 'download' }
        ];

        if (this.config?.allowDelete) {
            actions.push({ label: 'Delete', name: 'delete' });
        }

        return actions;
    }

    get tableColumns() {
        if (!this.columns?.length) {
            return [];
        }

        const dataColumns = this.columns.map((column) => {
            const fieldName =
                column.fieldName === 'createdDate' ? 'createdDateLabel' : column.fieldName;

            if (column.fieldName === 'title') {
                if (this.allowPreview) {
                    return this.applyColumnLayout({
                        label: column.label || 'Title',
                        fieldName: 'title',
                        type: 'button',
                        sortable: column.sortable === true,
                        typeAttributes: {
                            label: { fieldName: 'title' },
                            name: 'show_file_preview',
                            variant: 'base'
                        }
                    }, 'title');
                }

                return this.applyColumnLayout({
                    label: column.label || 'Title',
                    fieldName: 'titleUrl',
                    type: 'url',
                    sortable: column.sortable === true,
                    typeAttributes: {
                        label: { fieldName: 'title' },
                        target: '_self'
                    }
                }, 'title');
            }

            const tableColumn = this.applyColumnLayout(
                {
                    label: column.label,
                    fieldName,
                    type: fieldName === 'createdDateLabel' ? 'text' : column.type || 'text',
                    sortable: column.sortable === true
                },
                fieldName
            );

            if (column.typeAttributes && fieldName !== 'createdDateLabel') {
                tableColumn.typeAttributes = column.typeAttributes;
            }

            return tableColumn;
        });

        return [
            ...dataColumns,
            {
                type: 'action',
                initialWidth: 52,
                typeAttributes: { rowActions: this.rowActions }
            }
        ];
    }

    applyColumnLayout(column, fieldName) {
        const layout = { ...column };

        if (COLUMN_WIDTHS[fieldName]) {
            layout.initialWidth = COLUMN_WIDTHS[fieldName];
        }

        if (fieldName === 'title' || fieldName === 'titleUrl') {
            layout.wrapText = true;
            layout.cellAttributes = {
                alignment: 'left',
                class: 'slds-text-align_left slds-cell-wrap mf-file-title-cell'
            };
            layout.headerAttributes = {
                class: 'slds-text-align_left'
            };
        } else if (['fileType', 'contentSizeLabel', 'createdDateLabel'].includes(fieldName)) {
            layout.cellAttributes = { class: 'slds-truncate' };
        }

        return layout;
    }

    @wire(getFileListForRecord, { recordId: '$recordId' })
    wiredFileList(result) {
        this.wiredFileListResult = result;
        this.isLoading = true;
        this.errorMessage = undefined;

        if (result.data) {
            this.config = result.data.config;
            this.files = result.data.files || [];
            this.columns = result.data.config?.columns || [];
            this.resolvedObjectApiName = result.data.resolvedObjectApiName;
            this.resolvedRecordTypeDeveloperName =
                result.data.resolvedRecordTypeDeveloperName;
            this.clearPreviewState();
            this.isLoading = false;
        } else if (result.error) {
            this.config = null;
            this.files = [];
            this.columns = [];
            this.clearPreviewState();
            this.errorMessage = this.reduceError(result.error);
            this.isLoading = false;
        }
    }

    handleRefresh() {
        this.isLoading = true;
        refreshApex(this.wiredFileListResult).finally(() => {
            this.isLoading = false;
        });
    }

    handleToggleSearch() {
        this.showSearch = !this.showSearch;

        if (!this.showSearch) {
            this.clearFilters();
        }
    }

    handleSearchChange(event) {
        this.searchTerm = event.target.value;
    }

    handleCreatedDateFromChange(event) {
        this.createdDateFrom = event.target.value;
    }

    handleCreatedDateToChange(event) {
        this.createdDateTo = event.target.value;
    }

    clearFilters() {
        this.searchTerm = '';
        this.createdDateFrom = '';
        this.createdDateTo = '';
    }

    fileMatchesSearch(file, term) {
        const values = [
            file.title,
            file.fileType,
            file.fileExtension,
            file.ownerName,
            file.contentSizeLabel,
            file.createdDateLabel
        ];

        return values.some((value) => (value || '').toLowerCase().includes(term));
    }

    fileMatchesDateRange(file, fromValue, toValue) {
        if (!fromValue && !toValue) {
            return true;
        }

        if (!file.createdDate) {
            return false;
        }

        const fileDay = this.toUtcDay(new Date(file.createdDate));

        if (fromValue) {
            const fromDay = this.toUtcDay(this.parseDateInput(fromValue));

            if (fileDay < fromDay) {
                return false;
            }
        }

        if (toValue) {
            const toDay = this.toUtcDay(this.parseDateInput(toValue));

            if (fileDay > toDay) {
                return false;
            }
        }

        return true;
    }

    parseDateInput(value) {
        const [year, month, day] = value.split('-').map(Number);
        return new Date(year, month - 1, day);
    }

    toUtcDay(date) {
        return Date.UTC(date.getFullYear(), date.getMonth(), date.getDate());
    }

    handleUploadFinished() {
        this.handleRefresh();
    }

    handleRowAction(event) {
        const actionName = event.detail.action.name;
        const row = event.detail.row;

        if (actionName === 'show_file_preview') {
            this.selectFileForPreview(row);
        } else if (actionName === 'view_record') {
            this.navigateToFile(row.contentDocumentId);
        } else if (actionName === 'download') {
            this.downloadFile(row);
        }
    }

    selectFileForPreview(row) {
        this.selectedPreviewFile = row;
        this.pdfPreviewPages = [];
        this.pendingPdfPreviewPage = null;
        this.nextPdfPage = 0;
        this.pdfPreviewComplete = false;
        this.pdfPreviewFailed = false;
        this.previewContentIdMode = 'version';
        this.previewImageLoaded = false;
        this.isPreviewLoading = Boolean(row?.isImage || row?.isPdf);

        if (row?.isPdf) {
            this.appendPdfPreviewPage();
        }
    }

    handleImagePreviewLoad() {
        this.previewImageLoaded = true;
        this.isPreviewLoading = false;
    }

    handleImagePreviewError() {
        this.previewImageLoaded = false;
        this.isPreviewLoading = false;
    }

    getPreviewContentId(row) {
        if (this.previewContentIdMode === 'document') {
            return row.contentDocumentId;
        }

        return row.contentVersionId;
    }

    appendPdfPreviewPage() {
        if (this.pdfPreviewComplete || !this.selectedPreviewFile) {
            return;
        }

        const row = this.selectedPreviewFile;
        const pageNum = this.nextPdfPage;
        const url = buildRenditionPreviewUrl({
            versionId: row.contentVersionId,
            contentId: this.getPreviewContentId(row),
            rendition: getPreviewRendition(true),
            page: pageNum
        });

        if (!url) {
            this.pdfPreviewFailed = true;
            this.pdfPreviewComplete = true;
            this.pendingPdfPreviewPage = null;
            return;
        }

        this.pendingPdfPreviewPage = {
            key: `${row.contentDocumentId}-pending-${pageNum}`,
            url,
            pageNum
        };
    }

    handlePdfPageLoad(event) {
        const pageNum = Number(event.target.dataset.page);

        if (
            Number.isNaN(pageNum) ||
            this.pdfPreviewComplete ||
            !this.pendingPdfPreviewPage ||
            pageNum !== this.pendingPdfPreviewPage.pageNum
        ) {
            return;
        }

        const row = this.selectedPreviewFile;
        const loadedPage = {
            key: `${row.contentDocumentId}-${pageNum}`,
            url: this.pendingPdfPreviewPage.url,
            pageNum
        };

        this.pdfPreviewPages = [...this.pdfPreviewPages, loadedPage];
        this.pendingPdfPreviewPage = null;

        if (pageNum === 0) {
            this.isPreviewLoading = false;
        }

        this.nextPdfPage = pageNum + 1;
        this.appendPdfPreviewPage();
    }

    handlePdfPageError(event) {
        const pageNum = Number(event.target.dataset.page);

        if (Number.isNaN(pageNum) || !this.pendingPdfPreviewPage) {
            return;
        }

        const row = this.selectedPreviewFile;

        this.pendingPdfPreviewPage = null;

        if (pageNum === 0) {
            if (this.previewContentIdMode === 'version' && row?.contentDocumentId) {
                this.previewContentIdMode = 'document';
                this.pdfPreviewPages = [];
                this.nextPdfPage = 0;
                this.appendPdfPreviewPage();
                return;
            }

            this.pdfPreviewFailed = true;
        }

        this.isPreviewLoading = false;
        this.pdfPreviewComplete = true;
    }

    clearPreviewState() {
        this.selectedPreviewFile = null;
        this.pdfPreviewPages = [];
        this.pendingPdfPreviewPage = null;
        this.nextPdfPage = 0;
        this.pdfPreviewComplete = false;
        this.pdfPreviewFailed = false;
        this.previewContentIdMode = 'version';
        this.isPreviewLoading = false;
        this.previewImageLoaded = false;
    }

    downloadFile(row) {
        const downloadUrl =
            row.downloadUrl ||
            `/sfc/servlet.shepherd/document/download/${row.contentDocumentId}`;

        window.open(downloadUrl, '_blank');
    }

    navigateToFile(contentDocumentId) {
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: contentDocumentId,
                objectApiName: 'ContentDocument',
                actionName: 'view'
            }
        });
    }

    reduceError(error) {
        if (Array.isArray(error?.body)) {
            return error.body.map((item) => item.message).join(', ');
        }
        return error?.body?.message || error?.message || 'Unable to load files.';
    }
}
