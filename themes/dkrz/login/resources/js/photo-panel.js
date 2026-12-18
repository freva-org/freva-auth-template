(() => {
    const slides = document.querySelectorAll('.image-container .slide');
    const counter = document.getElementById('current-slide');
    const autoplay = window.matchMedia('(min-width: 769px) and (prefers-reduced-motion: no-preference)');
    let current = 0;
    let timer;

    function advance(step) {
        slides[current].classList.remove('active');
        current = (current + step + slides.length) % slides.length;
        slides[current].classList.add('active');
        counter.textContent = current + 1;
    }

    function restart() {
        clearInterval(timer);
        if (autoplay.matches) timer = setInterval(() => advance(1), 5000);
    }

    for (const [id, step] of [['prev-slide', -1], ['next-slide', 1]]) {
        document.getElementById(id).addEventListener('click', () => {
            advance(step);
            restart();
        });
    }
    autoplay.addEventListener('change', restart);
    restart();
})();
