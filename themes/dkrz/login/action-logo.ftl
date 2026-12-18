<div class="logo">
    <picture>
        <#if (properties.brandDarkMode!"true") == "true" && properties.brandLogoDark?has_content>
            <source srcset="${url.resourcesPath}/${properties.brandLogoDark}" media="(prefers-color-scheme: dark)">
        </#if>
        <img src="${url.resourcesPath}/${properties.brandLogo}" alt="${properties.brandName}">
    </picture>
</div>
