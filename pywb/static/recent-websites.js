// Fills the recent websites section of the homepage, using the snapshot
// written by bin/recent_websites.
document.addEventListener('DOMContentLoaded', () => {
  const container = document.getElementById('recent-websites');
  if (!container) return;

  fetch(container.dataset.src)
    .then((response) => {
      if (!response.ok) throw new Error(`${response.url} returned ${response.status}`);
      return response.json();
    })
    .then((sites) => {
      if (sites.length === 0) return;
      sites.forEach((site) => container.appendChild(card(site)));
      document.getElementById('recent-websites-section').hidden = false;
    })
    .catch((error) => console.warn('Unable to load recent websites:', error));
});

// Fills in a copy of the card template in search.html.
function card(site) {
  const fragment = document.getElementById('recent-website-card').content.cloneNode(true);
  fragment.querySelector('.site-link').href = site.url;
  const img = fragment.querySelector('img');
  img.src = site.thumbnail;
  img.alt = site.title;
  fragment.querySelector('.site-title').textContent = site.title;
  fragment.querySelector('.site-date').textContent = site.date;
  const collection = fragment.querySelector('.featured-sites-collection');
  collection.href = site.collection.url;
  collection.textContent = site.collection.title;
  return fragment;
}
