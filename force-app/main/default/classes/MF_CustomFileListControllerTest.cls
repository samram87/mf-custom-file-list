/**
 * @description Tests for MF_CustomFileListController.
 * @author      Samuel Ramirez <sam@sramirez.net>
 *              MiaForce LLC
 */
@IsTest
private class MF_CustomFileListControllerTest {

    @IsTest
    static void testGetFileListForRecord_returnsFilesForAccount() {
        Account account = new Account(Name = 'MF File List Test Account');
        insert account;

        ContentVersion version = new ContentVersion(
            Title = 'Test Document',
            PathOnClient = 'test.pdf',
            VersionData = Blob.valueOf('PDF test content'),
            IsMajorVersion = true
        );
        insert version;

        version = [
            SELECT ContentDocumentId
            FROM ContentVersion
            WHERE Id = :version.Id
        ];

        insert new ContentDocumentLink(
            ContentDocumentId = version.ContentDocumentId,
            LinkedEntityId = account.Id,
            ShareType = 'V',
            Visibility = 'AllUsers'
        );

        Test.startTest();
        MF_CustomFileListController.FileListResult result =
            MF_CustomFileListController.getFileListForRecord(account.Id);
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertNotEquals(null, result.config, 'Account should match default config');
        System.assertEquals('Account', result.resolvedObjectApiName);
        System.assertEquals('Account_Default', result.config.developerName);
        System.assertEquals(true, result.config.allowPreview);
        System.assertEquals(1, result.files.size(), 'One linked file expected');
        System.assertEquals('Test Document', result.files[0].title);
        System.assertEquals(
            '/lightning/r/ContentDocument/' + version.ContentDocumentId + '/view',
            result.files[0].titleUrl
        );
        System.assertEquals(
            '/sfc/servlet.shepherd/document/download/' + version.ContentDocumentId,
            result.files[0].downloadUrl
        );
    }

    @IsTest
    static void testGetFileListForRecord_noMatchingConfig() {
        Contact contact = new Contact(LastName = 'MF File List Test Contact');
        insert contact;

        Test.startTest();
        MF_CustomFileListController.FileListResult result =
            MF_CustomFileListController.getFileListForRecord(contact.Id);
        Test.stopTest();

        System.assertEquals(null, result.config, 'Contact has no CMDT config');
        System.assertEquals(true, result.files.isEmpty());
        System.assertEquals('Contact', result.resolvedObjectApiName);
    }

    @IsTest
    static void testResolveConfig_usesObjectDefaultWhenRecordTypeMissing() {
        MF_File_List_Config__mdt config = MF_CustomFileListController.resolveConfig(
            'Account',
            null
        );

        System.assertNotEquals(null, config);
        System.assertEquals('Account', config.Object_API_Name__c);
        System.assertEquals(true, String.isBlank(config.Record_Type_Developer_Name__c));
    }

    @IsTest
    static void testParseExtensionFilter_andFormatFileSize() {
        Set<String> extensions = MF_CustomFileListController.parseExtensionFilter('pdf, docx,.PNG');
        System.assertEquals(true, extensions.contains('pdf'));
        System.assertEquals(true, extensions.contains('docx'));
        System.assertEquals(true, extensions.contains('png'));

        System.assertEquals('0 B', MF_CustomFileListController.formatFileSize(0));
        System.assertEquals('512 B', MF_CustomFileListController.formatFileSize(512));
        System.assertEquals('1.0 KB', MF_CustomFileListController.formatFileSize(1024));
        System.assertEquals(
            '3 Jul 2026',
            MF_CustomFileListController.formatCreatedDate(Datetime.newInstance(2026, 7, 3, 10, 30, 0))
        );
    }

    @IsTest
    static void testIsImageFile_andImagePreviewUrl() {
        System.assertEquals(true, MF_CustomFileListController.isImageFile('png', null));
        System.assertEquals(true, MF_CustomFileListController.isImageFile(null, 'PNG'));
        System.assertEquals(false, MF_CustomFileListController.isImageFile('pdf', 'PDF'));

        ContentVersion version = new ContentVersion(
            Title = 'Image',
            PathOnClient = 'image.png',
            VersionData = Blob.valueOf('image'),
            IsMajorVersion = true
        );
        insert version;

        version = [SELECT Id FROM ContentVersion WHERE Id = :version.Id];
        String previewUrl = MF_CustomFileListController.buildRenditionPreviewUrl(
            version.Id,
            version.Id,
            'THUMB720BY480',
            0
        );

        System.assert(previewUrl.contains('renditionDownload'));
        System.assert(previewUrl.contains('versionId=' + version.Id));
        System.assert(previewUrl.contains('contentId=' + version.Id));
        System.assert(previewUrl.contains('operationContext=CHATTER'));
        System.assert(previewUrl.contains('page=0'));
    }

    @IsTest
    static void testIsPdfFile() {
        System.assertEquals(true, MF_CustomFileListController.isPdfFile('pdf', null));
        System.assertEquals(true, MF_CustomFileListController.isPdfFile(null, 'PDF'));
        System.assertEquals(false, MF_CustomFileListController.isPdfFile('png', 'PNG'));
    }

    @IsTest
    static void testBuildRenditionPreviewUrl_forPdfPage() {
        ContentVersion version = new ContentVersion(
            Title = 'Document',
            PathOnClient = 'document.pdf',
            VersionData = Blob.valueOf('%PDF-1.4'),
            IsMajorVersion = true
        );
        insert version;

        version = [SELECT Id FROM ContentVersion WHERE Id = :version.Id];
        String previewUrl = MF_CustomFileListController.buildRenditionPreviewUrl(
            version.Id,
            version.Id,
            'SVGZ',
            1
        );

        System.assert(previewUrl.contains('rendition=SVGZ'));
        System.assert(previewUrl.contains('page=1'));
    }

    @IsTest
    static void testGetFileListForRecord_returnsPdfFlagForAccount() {
        Account account = new Account(Name = 'MF PDF Preview Account');
        insert account;

        ContentVersion version = new ContentVersion(
            Title = 'Preview PDF',
            PathOnClient = 'preview.pdf',
            VersionData = Blob.valueOf('%PDF-1.4 test'),
            IsMajorVersion = true
        );
        insert version;

        version = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :version.Id];

        insert new ContentDocumentLink(
            ContentDocumentId = version.ContentDocumentId,
            LinkedEntityId = account.Id,
            ShareType = 'V',
            Visibility = 'AllUsers'
        );

        MF_CustomFileListController.FileListResult result =
            MF_CustomFileListController.getFileListForRecord(account.Id);

        System.assertEquals(1, result.files.size());
        System.assertEquals(true, result.files[0].isPdf);
        System.assertNotEquals(null, result.files[0].contentVersionId);
    }

    @IsTest
    static void testGetFileListForRecord_nullRecordIdThrows() {
        Boolean exceptionThrown = false;

        try {
            MF_CustomFileListController.getFileListForRecord(null);
        } catch (AuraHandledException ex) {
            exceptionThrown = true;
        }

        System.assertEquals(true, exceptionThrown);
    }

    @IsTest
    static void testOpportunityConfig_appliesFileTypeFilter() {
        Opportunity opportunity = new Opportunity(
            Name = 'MF File List Test Opportunity',
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(30)
        );
        insert opportunity;

        ContentVersion allowed = new ContentVersion(
            Title = 'Allowed PDF',
            PathOnClient = 'allowed.pdf',
            VersionData = Blob.valueOf('allowed'),
            IsMajorVersion = true
        );
        ContentVersion blocked = new ContentVersion(
            Title = 'Blocked TXT',
            PathOnClient = 'blocked.txt',
            VersionData = Blob.valueOf('blocked'),
            IsMajorVersion = true
        );
        insert new List<ContentVersion>{ allowed, blocked };

        allowed = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :allowed.Id];
        blocked = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :blocked.Id];

        insert new List<ContentDocumentLink>{
            new ContentDocumentLink(
                ContentDocumentId = allowed.ContentDocumentId,
                LinkedEntityId = opportunity.Id,
                ShareType = 'V',
                Visibility = 'AllUsers'
            ),
            new ContentDocumentLink(
                ContentDocumentId = blocked.ContentDocumentId,
                LinkedEntityId = opportunity.Id,
                ShareType = 'V',
                Visibility = 'AllUsers'
            )
        };

        Test.startTest();
        MF_CustomFileListController.FileListResult result =
            MF_CustomFileListController.getFileListForRecord(opportunity.Id);
        Test.stopTest();

        System.assertEquals('Opportunity_Default', result.config.developerName);
        System.assertEquals(1, result.files.size(), 'TXT should be filtered out');
        System.assertEquals('Allowed PDF', result.files[0].title);
    }
}
