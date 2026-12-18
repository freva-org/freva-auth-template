<#-- The base layout calls this hook after the form. Keep Keycloak's own
     profile fields, validation, password controls and action URLs. -->
<#macro content>
    <#local pages = ["login-update-profile", "login-update-password", "login-verify-email",
                     "register", "login-reset-password", "login-oauth-grant",
                     "idp-review-user-profile", "error"]>
    <#if pages?seq_contains(pageId!'')>
        <style>
            <#include "brand-vars.ftl">
        </style>
        <link rel="stylesheet" href="${url.resourcesPath}/css/action-card.css">
        <#if pageId == "login-update-password" || pageId == "register">
            <link rel="stylesheet" href="${url.resourcesPath}/css/update-password.css">
        </#if>
        <#include "action-logo.ftl">
    </#if>
</#macro>
