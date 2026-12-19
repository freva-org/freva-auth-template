<!DOCTYPE html>
<html>
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <meta name="robots" content="noindex, nofollow">
    
    <title>${msg("logoutConfirmTitle")}</title>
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
        
        .logout-container {
            background: var(--surface);
            border-radius: 8px;
            box-shadow: 0 4px 6px rgba(0, 0, 0, 0.1);
            padding: 40px;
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
        
        .logout-message {
            font-size: 18px;
            margin-bottom: 30px;
            color: var(--text-secondary);
            line-height: 1.5;
        }
        
        .button-group {
            display: flex;
            gap: 15px;
            justify-content: center;
            margin-top: 30px;
        }
        
        .submit-button {
            background-color: var(--brand-accent);
            color: white;
            border: none;
            border-radius: 4px;
            padding: 12px 24px;
            font-size: 16px;
            cursor: pointer;
            transition: background-color 0.3s;
        }
        
        .submit-button:hover {
            background-color: var(--brand-accent-hover);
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
            text-decoration: none;
            display: inline-block;
        }
        
        .secondary-button:hover {
            background-color: #5a6268;
            text-decoration: none;
            color: white;
        }
        
        .footer {
            margin-top: 30px;
            padding-top: 20px;
            border-top: 1px solid var(--border-subtle);
            font-size: 14px;
            color: var(--text-muted);
        }
        
        .footer a {
            color: var(--text-muted);
            text-decoration: none;
        }
        
        .footer a:hover {
            text-decoration: underline;
        }
        
        @media (max-width: 768px) {
            .logout-container {
                margin: 10px;
                padding: 30px 20px;
            }
            
            .button-group {
                flex-direction: column;
            }
            
            .submit-button,
            .secondary-button {
                width: 100%;
            }
        }
    </style>
</head>

<body>
    <div class="logout-container">
        <div class="logo">
            <picture><#if (properties.brandDarkMode!"true") == "true" && properties.brandLogoDark?has_content><source srcset="${url.resourcesPath}/${properties.brandLogoDark}" media="(prefers-color-scheme: dark)" /></#if><img src="${url.resourcesPath}/${properties.brandLogo}" alt="${properties.brandName}" /></picture>
        </div>
        
        <h1>${msg("logoutConfirmTitle")}</h1>
        <p class="logout-message">${msg("logoutConfirmHeader")}</p>
        
        <form action="${url.logoutConfirmAction}" method="POST" onsubmit="confirmLogout.disabled = true; return true;">
            <input type="hidden" name="session_code" value="${logoutConfirm.code}">
            
            <div class="button-group">
                <button class="submit-button" name="confirmLogout" id="kc-logout" type="submit">
                    ${msg("doLogout")}
                </button>
                
                <#if (client.baseUrl)?has_content && !logoutConfirm.skipLink>
                    <a href="${client.baseUrl}" class="secondary-button">
                        ${kcSanitize(msg("backToApplication"))?no_esc}
                    </a>
                </#if>
            </div>
        </form>
        
        <div class="footer">
            <a href="mailto:${properties.supportEmail}?subject=Authentication%20Issue">Customer Support</a>
            <span style="margin: 0 10px;">|</span>
            <a href="${properties.termsUrl}">Terms of Service</a>
        </div>
    </div>
</body>
</html>
