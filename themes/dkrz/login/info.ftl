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
        
        body {
            min-height: 100vh;
            display: flex;
            align-items: center;
            justify-content: center;
            background-color: var(--page-bg);
        }
        
        .status-container {
            background: var(--surface);
            border-radius: 8px;
            box-shadow: 0 4px 6px rgba(0, 0, 0, 0.1);
            padding: 40px;
            overflow-wrap: anywhere;
            max-width: 500px;
            width: 100%;
            margin: 20px;
            text-align: center;
        }
        
        .logo {
            display: flex;
            justify-content: center;
            align-items: center;
            margin-bottom: 30px;
            width: 100%;
        }
        
        .logo img {
            max-height: 60px;
            width: auto;
        }
        
        h1 {
            font-size: 28px;
            margin-bottom: 20px;
            color: var(--text);
        }
        
        .status-message {
            font-size: 18px;
            margin-bottom: 20px;
            color: var(--text);
        }
        
        .status-description {
            color: var(--text-muted);
            margin-bottom: 30px;
            line-height: 1.5;
        }
        
        .action-list {
            list-style-position: inside;
            margin-top: 12px;
            line-height: 1.6;
        }

        .secondary-button {
            background-color: #6c757d;
            color: white;
            border: none;
            border-radius: 4px;
            padding: 12px 24px;
            font-size: 16px;
            cursor: pointer;
            transition: background-color 0.3s;
            margin: 10px;
            text-decoration: none;
            display: inline-block;
        }
        
        .secondary-button:hover {
            background-color: #5a6268;
            text-decoration: none;
            color: white;
        }
        
        #kc-error-message {
            background-color: var(--error-bg);
            color: var(--error-text);
            padding: 10px;
            border-radius: 4px;
            margin-bottom: 20px;
        }
        
        .info-text {
            background-color: var(--info-bg);
            border-left: 4px solid #2196f3;
            padding: 15px;
            margin-bottom: 20px;
            border-radius: 4px;
        }
        
        @media (max-width: 768px) {
            .status-container {
                margin: 10px;
                padding: 30px 20px;
            }
        }
    </style>
</head>

<body>
    <div class="status-container">
        <div class="logo">
            <picture><#if (properties.brandDarkMode!"true") == "true" && properties.brandLogoDark?has_content><source srcset="${url.resourcesPath}/${properties.brandLogoDark}" media="(prefers-color-scheme: dark)" /></#if><img src="${url.resourcesPath}/${properties.brandLogo}" alt="${properties.brandName}" /></picture>
        </div>
        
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
                <a class="secondary-button" id="backToApplication" href="${pageRedirectUri}">${msg("backToApplication")}</a>
            <#elseif actionUri?has_content>
                <a class="secondary-button" id="proceedWithAction" href="${actionUri}">${msg("proceedWithAction")}</a>
            <#elseif (client.baseUrl)?has_content>
                <a class="secondary-button" id="backToApplication" href="${client.baseUrl}">${msg("backToApplication")}</a>
            </#if>
        </#if>
    </div>
</body>
</html>