<!DOCTYPE html>
<html>
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <meta name="robots" content="noindex, nofollow">
    
    <title>${properties.brandTitle!realm.name}</title>
    <link rel="icon" href="${url.resourcesPath}/${properties.brandFavicon}" />
    
    <style>
        <#include "brand-vars.ftl">
        * {
            box-sizing: border-box;
            margin: 0;
            padding: 0;
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Oxygen, Ubuntu, Cantarell, 'Open Sans', 'Helvetica Neue', sans-serif;
        }
        
    </style>
    <link rel="stylesheet" href="${url.resourcesPath}/css/action-card.css">
</head>

<body>
    <div class="status-container">
        <#include "action-logo.ftl">

        <#-- Keycloak also uses this page to confirm actions before running them. -->
        <#if messageHeader?has_content>
            <h1>${kcSanitize(msg(messageHeader))?no_esc}</h1>
        </#if>
        <#if message?has_content>
            <div class="info-text">
                <p>${kcSanitize(message.summary)?no_esc}</p>
                <#if requiredActions?has_content>
                    <ol class="action-list">
                        <#list requiredActions as action>
                            <li>${kcSanitize(msg("requiredAction." + action))?no_esc}</li>
                        </#list>
                    </ol>
                </#if>
            </div>
        </#if>

        <#if !(skipLink??)>
            <#if pageRedirectUri?has_content>
                <a class="secondary-button" id="backToApplication" href="${pageRedirectUri}">${kcSanitize(msg("backToApplication"))?no_esc}</a>
            <#elseif actionUri?has_content>
                <a class="secondary-button" id="proceedWithAction" href="${actionUri}">${kcSanitize(msg("proceedWithAction"))?no_esc}</a>
            <#elseif (client.baseUrl)?has_content>
                <a class="secondary-button" id="backToApplication" href="${client.baseUrl}">${kcSanitize(msg("backToApplication"))?no_esc}</a>
            </#if>
        </#if>
    </div>
</body>
</html>