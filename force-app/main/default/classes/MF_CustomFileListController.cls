/**
 * @description Controller for mf-custom-file-list.
 *              Resolves CMDT configuration by object + record type and loads linked Files.
 * @author      Samuel Ramirez <sam@sramirez.net>
 *              MiaForce LLC
 */
public with sharing class MF_CustomFileListController {

    private static final String PREVIEW_RENDITION_THUMB = 'THUMB720BY480';
    private static final String PREVIEW_RENDITION_PDF = 'SVGZ';
    private static final String PREVIEW_OPERATION_CONTEXT = 'CHATTER';

    private static final Set<String> IMAGE_EXTENSIONS = new Set<String>{
        'png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp', 'svg'
    };

    private static final String DEFAULT_COLUMNS_JSON =
        '[{"fieldName":"title","label":"Title","type":"text","sortable":true},' +
        '{"fieldName":"fileType","label":"Type","type":"text","sortable":true},' +
        '{"fieldName":"contentSizeLabel","label":"Size","type":"text","sortable":true},' +
        '{"fieldName":"createdDateLabel","label":"Created","type":"text","sortable":true},' +
        '{"fieldName":"ownerName","label":"Owner","type":"text","sortable":true}]';

    public class ColumnDefinition {
        @AuraEnabled public String fieldName;
        @AuraEnabled public String label;
        @AuraEnabled public String type;
        @AuraEnabled public Boolean sortable;
        @AuraEnabled public Object typeAttributes;
    }

    public class FileListConfig {
        @AuraEnabled public String developerName;
        @AuraEnabled public String label;
        @AuraEnabled public String objectApiName;
        @AuraEnabled public String recordTypeDeveloperName;
        @AuraEnabled public String sectionTitle;
        @AuraEnabled public List<ColumnDefinition> columns;
        @AuraEnabled public String sortField;
        @AuraEnabled public String sortDirection;
        @AuraEnabled public Integer pageSize;
        @AuraEnabled public Boolean allowUpload;
        @AuraEnabled public Boolean allowDelete;
        @AuraEnabled public Boolean allowPreview;
        @AuraEnabled public String fileTypeFilter;
    }

    public class FileRow {
        @AuraEnabled public String contentDocumentId;
        @AuraEnabled public String contentDocumentLinkId;
        @AuraEnabled public String contentVersionId;
        @AuraEnabled public String title;
        @AuraEnabled public String titleUrl;
        @AuraEnabled public String previewUrl;
        @AuraEnabled public String downloadUrl;
        @AuraEnabled public String imagePreviewUrl;
        @AuraEnabled public Boolean isImage;
        @AuraEnabled public Boolean isPdf;
        @AuraEnabled public String fileType;
        @AuraEnabled public String fileExtension;
        @AuraEnabled public Integer contentSize;
        @AuraEnabled public String contentSizeLabel;
        @AuraEnabled public Datetime createdDate;
        @AuraEnabled public String createdDateLabel;
        @AuraEnabled public String ownerName;
    }

    public class FileListResult {
        @AuraEnabled public FileListConfig config;
        @AuraEnabled public List<FileRow> files;
        @AuraEnabled public String resolvedRecordTypeDeveloperName;
        @AuraEnabled public String resolvedObjectApiName;
    }

    @AuraEnabled(cacheable=true)
    public static FileListResult getFileListForRecord(Id recordId) {
        if (recordId == null) {
            throw new AuraHandledException('Record Id is required.');
        }

        RecordContext context = resolveRecordContext(recordId);
        MF_File_List_Config__mdt matchedConfig = resolveConfig(
            context.objectApiName,
            context.recordTypeDeveloperName
        );

        FileListResult result = new FileListResult();
        result.resolvedObjectApiName = context.objectApiName;
        result.resolvedRecordTypeDeveloperName = context.recordTypeDeveloperName;

        if (matchedConfig == null) {
            result.config = null;
            result.files = new List<FileRow>();
            return result;
        }

        FileListConfig configWrapper = toConfigWrapper(matchedConfig);
        result.config = configWrapper;
        result.files = queryLinkedFiles(recordId, configWrapper);
        return result;
    }

    @TestVisible
    private class RecordContext {
        public String objectApiName;
        public String recordTypeDeveloperName;
    }

    @TestVisible
    private static RecordContext resolveRecordContext(Id recordId) {
        Schema.SObjectType token = recordId.getSObjectType();
        if (token == null) {
            throw new AuraHandledException('Unsupported record Id.');
        }

        Schema.DescribeSObjectResult describe = token.getDescribe();
        if (!describe.isAccessible()) {
            throw new AuraHandledException('You do not have access to this record.');
        }

        RecordContext context = new RecordContext();
        context.objectApiName = describe.getName();
        context.recordTypeDeveloperName = null;

        Map<String, Schema.SObjectField> fieldMap = describe.fields.getMap();
        if (!fieldMap.containsKey('RecordTypeId')) {
            return context;
        }

        String queryString =
            'SELECT RecordType.DeveloperName FROM ' +
            String.escapeSingleQuotes(context.objectApiName) +
            ' WHERE Id = :recordId LIMIT 1';

        SObject record = Database.query(queryString);
        SObject recordType = record.getSObject('RecordType');
        if (recordType != null) {
            context.recordTypeDeveloperName = (String) recordType.get('DeveloperName');
        }

        return context;
    }

    @TestVisible
    private static MF_File_List_Config__mdt resolveConfig(
        String objectApiName,
        String recordTypeDeveloperName
    ) {
        List<MF_File_List_Config__mdt> configs = [
            SELECT DeveloperName, Label, Object_API_Name__c, Record_Type_Developer_Name__c,
                   Section_Title__c, Columns_JSON__c, Sort_Field__c, Sort_Direction__c,
                   Page_Size__c, Allow_Upload__c, Allow_Delete__c, Allow_Preview__c,
                   File_Type_Filter__c
            FROM MF_File_List_Config__mdt
            WHERE Is_Active__c = true
              AND Object_API_Name__c = :objectApiName
        ];

        MF_File_List_Config__mdt recordTypeMatch = null;
        MF_File_List_Config__mdt objectDefault = null;

        for (MF_File_List_Config__mdt config : configs) {
            if (String.isBlank(config.Record_Type_Developer_Name__c)) {
                objectDefault = config;
                continue;
            }

            if (
                String.isNotBlank(recordTypeDeveloperName) &&
                config.Record_Type_Developer_Name__c.equalsIgnoreCase(recordTypeDeveloperName)
            ) {
                recordTypeMatch = config;
            }
        }

        return recordTypeMatch != null ? recordTypeMatch : objectDefault;
    }

    @TestVisible
    private static FileListConfig toConfigWrapper(MF_File_List_Config__mdt config) {
        FileListConfig wrapper = new FileListConfig();
        wrapper.developerName = config.DeveloperName;
        wrapper.label = config.Label;
        wrapper.objectApiName = config.Object_API_Name__c;
        wrapper.recordTypeDeveloperName = config.Record_Type_Developer_Name__c;
        wrapper.sectionTitle = String.isNotBlank(config.Section_Title__c)
            ? config.Section_Title__c
            : 'Files';
        wrapper.sortField = String.isNotBlank(config.Sort_Field__c)
            ? config.Sort_Field__c.toLowerCase()
            : 'createdDate';
        wrapper.sortDirection = String.isNotBlank(config.Sort_Direction__c)
            ? config.Sort_Direction__c
            : 'Desc';
        wrapper.pageSize = config.Page_Size__c != null && config.Page_Size__c > 0
            ? Integer.valueOf(config.Page_Size__c)
            : 25;
        wrapper.allowUpload = config.Allow_Upload__c == true;
        wrapper.allowDelete = config.Allow_Delete__c == true;
        wrapper.allowPreview = config.Allow_Preview__c == true;
        wrapper.fileTypeFilter = config.File_Type_Filter__c;
        wrapper.columns = parseColumns(
            String.isNotBlank(config.Columns_JSON__c)
                ? config.Columns_JSON__c
                : DEFAULT_COLUMNS_JSON
        );
        return wrapper;
    }

    @TestVisible
    private static List<ColumnDefinition> parseColumns(String columnsJson) {
        List<ColumnDefinition> columns = new List<ColumnDefinition>();

        for (Object item : (List<Object>) JSON.deserializeUntyped(columnsJson)) {
            Map<String, Object> columnMap = (Map<String, Object>) item;
            ColumnDefinition column = new ColumnDefinition();
            column.fieldName = (String) columnMap.get('fieldName');
            column.label = (String) columnMap.get('label');
            column.type = (String) columnMap.get('type');
            column.sortable = columnMap.containsKey('sortable')
                ? (Boolean) columnMap.get('sortable')
                : false;
            column.typeAttributes = columnMap.get('typeAttributes');
            columns.add(column);
        }

        return columns;
    }

    @TestVisible
    private static List<FileRow> queryLinkedFiles(Id recordId, FileListConfig config) {
        Set<String> allowedExtensions = parseExtensionFilter(config.fileTypeFilter);
        Integer limitSize = Math.min(Math.max(config.pageSize, 1), 200);

        String orderBy = buildOrderByClause(config.sortField, config.sortDirection);

        String queryString =
            'SELECT Id, ContentDocumentId, ContentDocument.Title, ContentDocument.FileType,' +
            ' ContentDocument.FileExtension, ContentDocument.ContentSize, ContentDocument.CreatedDate,' +
            ' ContentDocument.LatestPublishedVersionId, ContentDocument.Owner.Name' +
            ' FROM ContentDocumentLink' +
            ' WHERE LinkedEntityId = :recordId' +
            orderBy +
            ' LIMIT :limitSize';

        List<ContentDocumentLink> links = Database.query(queryString);
        List<FileRow> rows = new List<FileRow>();

        for (ContentDocumentLink link : links) {
            ContentDocument document = link.ContentDocument;
            if (document == null) {
                continue;
            }

            if (!allowedExtensions.isEmpty()) {
                String extension = String.isNotBlank(document.FileExtension)
                    ? document.FileExtension.toLowerCase()
                    : '';
                if (!allowedExtensions.contains(extension)) {
                    continue;
                }
            }

            FileRow row = new FileRow();
            row.contentDocumentLinkId = link.Id;
            row.contentDocumentId = document.Id;
            row.title = document.Title;
            row.contentVersionId = document.LatestPublishedVersionId;
            row.titleUrl = buildContentDocumentUrl(document.Id);
            row.previewUrl = row.titleUrl;
            row.downloadUrl = buildDownloadUrl(document.Id);
            row.fileExtension = document.FileExtension;
            row.isImage = isImageFile(document.FileExtension, document.FileType);
            row.isPdf = isPdfFile(document.FileExtension, document.FileType);
            row.imagePreviewUrl = row.isImage
                ? buildRenditionPreviewUrl(
                    document.LatestPublishedVersionId,
                    document.LatestPublishedVersionId,
                    PREVIEW_RENDITION_THUMB,
                    0
                )
                : null;
            row.fileType = document.FileType;
            row.contentSize = document.ContentSize != null
                ? Integer.valueOf(document.ContentSize)
                : 0;
            row.contentSizeLabel = formatFileSize(row.contentSize);
            row.createdDate = document.CreatedDate;
            row.createdDateLabel = formatCreatedDate(document.CreatedDate);
            row.ownerName = document.Owner != null ? document.Owner.Name : null;
            rows.add(row);
        }

        return rows;
    }

    @TestVisible
    private static String formatCreatedDate(Datetime value) {
        if (value == null) {
            return '';
        }

        return value.format('d MMM yyyy');
    }

    @TestVisible
    private static String buildContentDocumentUrl(Id contentDocumentId) {
        return '/lightning/r/ContentDocument/' + contentDocumentId + '/view';
    }

    @TestVisible
    private static String buildDownloadUrl(Id contentDocumentId) {
        return '/sfc/servlet.shepherd/document/download/' + contentDocumentId;
    }

    @TestVisible
    private static String buildRenditionPreviewUrl(
        Id contentVersionId,
        Id contentId,
        String rendition,
        Integer page
    ) {
        if (contentVersionId == null || contentId == null) {
            return null;
        }

        String safeRendition = String.isNotBlank(rendition) ? rendition : PREVIEW_RENDITION_THUMB;
        Integer safePage = page != null ? page : 0;

        return '/sfc/servlet.shepherd/version/renditionDownload' +
            '?rendition=' + EncodingUtil.urlEncode(safeRendition, 'UTF-8') +
            '&versionId=' + contentVersionId +
            '&operationContext=' + PREVIEW_OPERATION_CONTEXT +
            '&contentId=' + contentId +
            '&page=' + safePage;
    }

    @TestVisible
    private static Boolean isImageFile(String fileExtension, String fileType) {
        if (String.isNotBlank(fileExtension)) {
            return IMAGE_EXTENSIONS.contains(fileExtension.toLowerCase());
        }

        if (String.isBlank(fileType)) {
            return false;
        }

        String normalizedType = fileType.toLowerCase();
        return IMAGE_EXTENSIONS.contains(normalizedType) ||
            normalizedType.startsWith('jpg') ||
            normalizedType.startsWith('jpeg') ||
            normalizedType.startsWith('png') ||
            normalizedType.startsWith('gif');
    }

    @TestVisible
    private static Boolean isPdfFile(String fileExtension, String fileType) {
        if (String.isNotBlank(fileExtension)) {
            return 'pdf'.equalsIgnoreCase(fileExtension);
        }

        return String.isNotBlank(fileType) && 'pdf'.equalsIgnoreCase(fileType);
    }

    @TestVisible
    private static Set<String> parseExtensionFilter(String fileTypeFilter) {
        Set<String> extensions = new Set<String>();
        if (String.isBlank(fileTypeFilter)) {
            return extensions;
        }

        for (String token : fileTypeFilter.split(',')) {
            String normalized = token.trim().toLowerCase().removeStart('.');
            if (String.isNotBlank(normalized)) {
                extensions.add(normalized);
            }
        }

        return extensions;
    }

    @TestVisible
    private static String buildOrderByClause(String sortField, String sortDirection) {
        String direction = 'Desc'.equalsIgnoreCase(sortDirection) ? 'DESC' : 'ASC';
        String field = String.isNotBlank(sortField) ? sortField.toLowerCase() : 'createddate';

        if (field == 'title') {
            return ' ORDER BY ContentDocument.Title ' + direction;
        }
        if (field == 'filetype') {
            return ' ORDER BY ContentDocument.FileType ' + direction;
        }
        if (field == 'contentsize' || field == 'contentsizelabel') {
            return ' ORDER BY ContentDocument.ContentSize ' + direction;
        }
        if (field == 'ownername') {
            return ' ORDER BY ContentDocument.Owner.Name ' + direction;
        }

        return ' ORDER BY ContentDocument.CreatedDate ' + direction;
    }

    @TestVisible
    private static String formatFileSize(Integer bytes) {
        if (bytes == null || bytes <= 0) {
            return '0 B';
        }

        List<String> units = new List<String>{ 'B', 'KB', 'MB', 'GB', 'TB' };
        Decimal size = Decimal.valueOf(bytes);
        Integer unitIndex = 0;

        while (size >= 1024 && unitIndex < units.size() - 1) {
            size = size / 1024;
            unitIndex++;
        }

        return size.setScale(unitIndex == 0 ? 0 : 1) + ' ' + units[unitIndex];
    }
}
