<#-- The base layout calls this hook after the form. Keep Keycloak's own
     password fields, validation, visibility script and action URLs. -->
<#macro content>
    <#if (pageId!'') == "login-update-password">
        <style>
            <#include "brand-vars.ftl">
            #kc-form-buttons [name="login"] {
                --brand-accent: ${properties.brandButton!properties.brandAccent};
                --brand-accent-hover: ${properties.brandButtonHover!properties.brandAccentHover};
            }
        </style>
        <link rel="stylesheet" href="${url.resourcesPath}/css/photo-panel.css">
        <link rel="stylesheet" href="${url.resourcesPath}/css/update-password.css">
        <div class="password-brand">
            <#if (properties.loginShowLogo!"false") == "true">
                <picture>
                    <#if (properties.brandDarkMode!"true") == "true" && properties.brandLogoDark?has_content>
                        <source srcset="${url.resourcesPath}/${properties.brandLogoDark}" media="(prefers-color-scheme: dark)">
                    </#if>
                    <img src="${url.resourcesPath}/${properties.brandLogo}" alt="${properties.brandName}">
                </picture>
            <#else>
                ${properties.brandTitle}
            </#if>
        </div>
        <#include "photo-panel.ftl">
    </#if>
</#macro>
