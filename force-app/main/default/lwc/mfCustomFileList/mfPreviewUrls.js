/**
 * @description Native Salesforce rendition preview URL helpers.
 * @author      Samuel Ramirez <sam@sramirez.net>
 *              MiaForce LLC
 */
export const PREVIEW_RENDITION_THUMB = 'THUMB720BY480';
export const PREVIEW_RENDITION_PDF = 'SVGZ';
export const PREVIEW_OPERATION_CONTEXT = 'CHATTER';

export function buildRenditionPreviewUrl({
    versionId,
    contentId,
    rendition = PREVIEW_RENDITION_THUMB,
    page = 0,
    operationContext = PREVIEW_OPERATION_CONTEXT
}) {
    if (!versionId || !contentId) {
        return null;
    }

    const params = new URLSearchParams({
        rendition,
        versionId,
        operationContext,
        contentId,
        page: String(page)
    });

    return `/sfc/servlet.shepherd/version/renditionDownload?${params.toString()}`;
}

export function getPreviewRendition(isPdf) {
    return PREVIEW_RENDITION_THUMB;
}
