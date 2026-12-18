<div class="image-container">
    <div class="slide slide1 active"></div>
    <div class="slide slide2"></div>
    <div class="slide slide3"></div>
    <div class="slide slide4"></div>
    <div class="slide slide5"></div>
    <div class="overlay"></div>
    <div class="image-content">
        <h2>${properties.heroTitle}</h2>
        <p class="author">${properties.heroSubtitle}</p>
    </div>
    <div class="pagination">
        <span id="current-slide">1</span> of <span>5</span>
        <button type="button" aria-label="Previous" id="prev-slide">&lt;</button>
        <button type="button" aria-label="Next" id="next-slide">&gt;</button>
    </div>
</div>
<script defer src="${url.resourcesPath}/js/photo-panel.js"></script>
