(() => {
  document.querySelectorAll('[data-current-year]').forEach((node) => {
    node.textContent = String(new Date().getFullYear());
  });

  // The original COOBRA logo is preferred; the vector mark is a resilient fallback.
  document.querySelectorAll('img[data-fallback]').forEach((img) => {
    img.addEventListener('error', () => {
      const fallback = img.dataset.fallback;
      if (fallback && img.src !== new URL(fallback, document.baseURI).href) {
        img.src = fallback;
        img.removeAttribute('data-fallback');
      }
    }, { once: true });
  });

  // If a cover or illustration file is absent, offer a direct link to its URL.
  // GitHub Pages then serves the site's standard 404 page for that missing asset.
  document.querySelectorAll('img[data-resource-image]').forEach((img) => {
    img.addEventListener('error', () => {
      const link = document.createElement('a');
      link.className = 'resource-link';
      link.href = img.currentSrc || img.src;
      link.textContent = img.dataset.resourceLabel || 'Ouvrir le fichier';
      img.replaceWith(link);
    }, { once: true });
  });

  const main = document.querySelector('main[data-media-base]');
  if (!main) return;

  const mediaBase = main.dataset.mediaBase || '';
  const catalogUrl = main.dataset.mediaCatalog || '';
  const cleanName = (value) => {
    let decoded = String(value || '');
    try { decoded = decodeURIComponent(decoded); } catch (_) { /* Keep the original label. */ }
    return decoded
      .replace(/[_-]+/g, ' ')
      .replace(/\.[^.]+$/, '')
      .replace(/\s+/g, ' ')
      .trim();
  };
  const mediaTitle = (entry) => {
    const path = String(entry.file || '').replace(/^\/+/, '').toLowerCase();
    if (path === 'audio/coobra_p%2bq_en.mp3') {
      return document.documentElement.lang === 'en'
        ? 'COOBRA project audio presentation (English)'
        : 'Présentation audio du projet COOBRA (anglais)';
    }
    return cleanName(entry.title || entry.name || entry.file);
  };
  const mediaFolderAliases = {
    'articles': 'publications',
    'diapositives': 'slides',
    'presentations-html': 'presentations',
    'protocoles': 'protocols',
    'transcriptions': 'captions',
    'images-decouvertes': 'images',
    'documents-decouverts': 'documents'
  };
  const normalizeMediaPath = (file) => {
    let value = String(file || '').replace(/^\/+/, '');
    value = value.replace(/^fichiers\//, '');
    const parts = value.split('/');
    if (parts.length > 1 && mediaFolderAliases[parts[0]]) {
      parts[0] = mediaFolderAliases[parts[0]];
    }
    return parts.filter(Boolean).join('/');
  };
  const fileUrl = (file) => new URL(
    mediaBase + normalizeMediaPath(file).split('/').map(encodeURIComponent).join('/'),
    document.baseURI
  ).href;

  const makeLink = (href, label) => {
    const link = document.createElement('a');
    link.className = 'resource-link';
    link.href = href;
    link.textContent = label;
    link.target = '_blank';
    link.rel = 'noopener noreferrer';
    return link;
  };

  // PDF previews use their canonical local paths directly. A missing file opens
  // the normal site-level 404 page in the frame and through the open/download links.
  document.querySelectorAll('[data-pdf-viewer][data-file]').forEach((box) => {
    const url = fileUrl(box.dataset.file);
    const title = box.dataset.title || `Aperçu du document ${cleanName(box.dataset.file)}`;
    const actions = document.createElement('div');
    actions.className = 'pdf-actions';
    actions.append(
      makeLink(url, 'Ouvrir le document'),
      makeLink(url, 'Consulter ou télécharger le document')
    );
    const frame = document.createElement('iframe');
    frame.title = title;
    frame.loading = 'lazy';
    frame.src = `${url}#view=FitH&toolbar=1&navpanes=0`;
    frame.setAttribute('loading', 'lazy');
    const note = document.createElement('p');
    note.className = 'media-note';
    note.textContent = 'Le document peut également être ouvert ou téléchargé avec les liens ci-dessus.';
    box.replaceChildren(actions, frame, note);
  });

  const kindForExtension = (extension) => {
    const ext = String(extension || '').toLowerCase();
    if (['.mp4', '.m4v', '.webm', '.mov'].includes(ext)) return 'video';
    if (['.mp3', '.m4a', '.wav', '.ogg'].includes(ext)) return 'audio';
    if (['.vtt', '.srt', '.txt'].includes(ext)) return 'transcriptions';
    if (['.pdf', '.doc', '.docx', '.ppt', '.pptx', '.xls', '.xlsx', '.zip'].includes(ext)) return 'documents';
    if (['.png', '.jpg', '.jpeg', '.gif', '.svg', '.webp'].includes(ext)) return 'images';
    return 'other';
  };

  const createMediaCard = (entry, kind, vttByStem) => {
    const card = document.createElement('article');
    card.className = 'media-card';
    const title = mediaTitle(entry);
    const heading = document.createElement('h3');
    heading.textContent = title;
    card.append(heading);
    const url = fileUrl(entry.file);

    if (kind === 'video') {
      const video = document.createElement('video');
      video.controls = true;
      video.preload = 'metadata';
      video.playsInline = true;
      video.setAttribute('aria-label', `Vidéo : ${title}`);
      const source = document.createElement('source');
      source.src = url;
      source.type = entry.extension === '.webm' ? 'video/webm'
        : entry.extension === '.mov' ? 'video/quicktime'
        : entry.extension === '.m4v' ? 'video/x-m4v' : 'video/mp4';
      video.append(source);
      const stem = String(entry.file).split('/').pop().replace(/\.[^.]+$/, '').toLowerCase();
      const captionAliases = {
        'chiea26-1012_poster_video': 'captions/chiea26-1012_subtitles.vtt',
        'csedu2026': 'captions/csedu2026.vtt'
      };
      const captions = vttByStem.get(stem);
      const explicitCaption = captionAliases[stem];
      if (captions || explicitCaption) {
        const track = document.createElement('track');
        track.kind = 'captions';
        track.label = 'English captions';
        track.srclang = 'en';
        track.src = fileUrl(explicitCaption || captions.file);
        track.default = true;
        video.append(track);
      }
      card.append(video);
    } else if (kind === 'audio') {
      const audio = document.createElement('audio');
      audio.controls = true;
      audio.setAttribute('aria-label', `Enregistrement audio : ${title}`);
      audio.preload = 'metadata';
      const source = document.createElement('source');
      source.src = url;
      source.type = entry.extension === '.mp3' ? 'audio/mpeg'
        : entry.extension === '.ogg' ? 'audio/ogg'
        : entry.extension === '.wav' ? 'audio/wav' : 'audio/mp4';
      audio.append(source);
      card.append(audio);
    } else if (kind === 'images') {
      const img = document.createElement('img');
      img.src = url;
      img.alt = `Ressource graphique : ${title}`;
      img.loading = 'lazy';
      img.style.cssText = 'display:block;width:100%;height:auto;max-height:24rem;object-fit:contain;background:#f4f7f6;border-radius:.5rem;margin:.5rem 0';
      img.addEventListener('error', () => {
        const link = makeLink(url, 'Ouvrir l’image');
        img.replaceWith(link);
      }, { once: true });
      card.append(img);
    } else {
      const meta = document.createElement('p');
      meta.className = 'media-meta';
      meta.textContent = `${entry.category || kindForExtension(entry.extension)} · ${Math.max(1, Math.round((Number(entry.bytes) || 0) / 1024))} Ko`;
      card.append(meta);
    }

    const links = document.createElement('div');
    links.className = 'link-row';
    links.append(makeLink(url, kind === 'video' ? 'Ouvrir la vidéo'
      : kind === 'audio' ? 'Ouvrir l’enregistrement audio'
      : kind === 'images' ? 'Ouvrir le fichier image'
      : 'Ouvrir le fichier'));
    card.append(links);
    return card;
  };

  const hideEmptyMediaAreas = () => {
    document.querySelectorAll('[data-media-list], [data-external-video-list]').forEach((node) => {
      if (!node.children.length) node.hidden = true;
    });
    document.querySelectorAll('[data-external-video-group]').forEach((group) => {
      const list = group.querySelector('[data-external-video-list]');
      group.hidden = !list || list.hidden || !list.children.length;
    });
    document.querySelectorAll('[data-media-section]').forEach((section) => {
      const lists = section.querySelectorAll('[data-media-list], [data-external-video-list]');
      if (lists.length && [...lists].every((node) => node.hidden || !node.children.length)) section.hidden = true;
    });
  };

  const renderCatalog = (catalog) => {
    const files = Array.isArray(catalog.files) ? catalog.files : [];
    const externalVideos = Array.isArray(catalog.externalVideos) ? catalog.externalVideos : [];
    const captions = files.filter((file) => file.extension === '.vtt');
    const captionsByStem = new Map(captions.map((file) => [
      String(file.file).split('/').pop().replace(/\.[^.]+$/, '').toLowerCase(), file
    ]));

    document.querySelectorAll('[data-media-list]').forEach((container) => {
      const wantedKind = container.dataset.mediaList;
      const filtered = files.filter((file) => (file.category || kindForExtension(file.extension)) === wantedKind);
      if (filtered.length) {
        container.hidden = false;
        container.classList.add('media-library');
        container.replaceChildren(...filtered.map((entry) => createMediaCard(entry, wantedKind, captionsByStem)));
      }
    });

    document.querySelectorAll('[data-external-video-list]').forEach((container) => {
      if (!externalVideos.length) return;
      container.hidden = false;
      container.classList.add('media-library');
      const cards = externalVideos.map((item, index) => {
        const card = document.createElement('article');
        card.className = 'media-card';
        const heading = document.createElement('h3');
        heading.textContent = item.title || `Présentation vidéo ${index + 1}`;
        card.append(heading);
        const consent = document.createElement('div');
        consent.className = 'media-consent';
        const paragraph = document.createElement('p');
        paragraph.textContent = 'Le lecteur tiers ne se connecte qu’après votre action.';
        const button = document.createElement('button');
        button.type = 'button';
        button.textContent = 'Lire la vidéo';
        button.addEventListener('click', () => {
          let src = item.url;
          try {
            const parsed = new URL(src);
            if (parsed.hostname.includes('youtu.be')) {
              src = `https://www.youtube-nocookie.com/embed/${parsed.pathname.replace(/^\//, '')}`;
            } else if (parsed.hostname.includes('youtube.com') && !parsed.pathname.includes('/embed/')) {
              const videoId = parsed.searchParams.get('v');
              if (videoId) src = `https://www.youtube-nocookie.com/embed/${videoId}`;
            } else if (parsed.hostname.includes('youtube.com')) {
              src = src.replace('www.youtube.com', 'www.youtube-nocookie.com');
            }
          } catch (_) { /* Keep the supplied public URL. */ }
          const frame = document.createElement('iframe');
          frame.className = 'external-video';
          frame.src = src;
          frame.title = heading.textContent;
          frame.loading = 'lazy';
          frame.allow = 'accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share';
          frame.allowFullscreen = true;
          frame.referrerPolicy = 'strict-origin-when-cross-origin';
          consent.replaceChildren(frame);
        });
        consent.append(paragraph, button);
        card.append(consent);
        return card;
      });
      container.replaceChildren(...cards);
    });
    hideEmptyMediaAreas();
  };

  // Previews do not depend on the catalogue. It only supplies the optional media library.
  if (catalogUrl) {
    fetch(catalogUrl, { credentials: 'same-origin' })
      .then((response) => response.ok ? response.json() : Promise.reject())
      .then(renderCatalog)
      .catch(() => hideEmptyMediaAreas());
  } else {
    hideEmptyMediaAreas();
  }
})();
