(function () {
  'use strict';

  var asGrintaWebVersion = window.AS_GRINTA_WEB_VERSION || 'dev';
  var deploymentCheckInFlight = false;
  var deploymentCheckIntervalMs = 300000;
  var deploymentMarker = '_asg_release';
  var flutterFirstFrameSeen = false;
  var pendingDeploymentVersion = '';
  var updateNavigationInProgress = false;

  function extractDeploymentVersion(source) {
    var match = source.match(/AS_GRINTA_WEB_VERSION\s*=\s*['"]([^'"]+)['"]/);
    return match ? match[1] : '';
  }

  function clearCurrentDeploymentMarker() {
    try {
      var currentUrl = new URL(window.location.href);
      if (currentUrl.searchParams.get(deploymentMarker) !== asGrintaWebVersion) {
        return;
      }
      currentUrl.searchParams.delete(deploymentMarker);
      window.history.replaceState(null, '', currentUrl.toString());
    } catch (_) {}
  }

  function navigateToDeploymentVersion(freshVersion) {
    if (!freshVersion || updateNavigationInProgress) return false;
    try {
      var targetUrl = new URL(window.location.href);
      if (targetUrl.searchParams.get(deploymentMarker) === freshVersion) {
        return false;
      }
      targetUrl.searchParams.set(deploymentMarker, freshVersion);
      updateNavigationInProgress = true;
      if (window.asGrintaUpdate) {
        window.asGrintaUpdate.showStatus('Mise à jour de l’application…', false);
      }
      window.location.replace(targetUrl.toString());
      return true;
    } catch (_) {
      return false;
    }
  }

  // Rechargement « dur » demandé par le bouton Mise à jour : efface les
  // copies de l'application gardées sur l'appareil (sauf les accusés de
  // notification), puis recharge sur la nouvelle version. Le service worker
  // et l'abonnement aux notifications ne sont pas touchés. Si la page est
  // encore là quelques secondes après, on retente autrement.
  function hardReloadTo(version) {
    updateNavigationInProgress = true;
    if (window.asGrintaUpdate) {
      window.asGrintaUpdate.showStatus('Mise à jour de l’application…', false);
    }
    var target = '';
    try {
      var u = new URL(window.location.href);
      u.searchParams.set(deploymentMarker, version);
      target = u.toString();
    } catch (_) {
      target = window.location.href;
    }
    var clearing = Promise.resolve();
    if (window.caches && typeof caches.keys === 'function') {
      clearing = caches.keys().then(function (names) {
        return Promise.all(names.filter(function (name) {
          return name !== 'as-grinta-push-receipts';
        }).map(function (name) { return caches.delete(name); }));
      }).catch(function () {});
    }
    var go = function () {
      try { window.location.replace(target); } catch (_) {}
      setTimeout(function () {
        try { window.location.assign(target); } catch (_) {}
      }, 4000);
      setTimeout(function () {
        try { window.location.reload(); } catch (_) {}
      }, 8000);
      setTimeout(function () {
        // Toujours là : on rend la main pour permettre un nouvel essai.
        updateNavigationInProgress = false;
        if (window.asGrintaUpdate) window.asGrintaUpdate.hideStatus();
      }, 12000);
    };
    var started = false;
    function once() { if (!started) { started = true; go(); } }
    clearing.then(once);
    setTimeout(once, 2000);
  }

  // L'appli déjà ouverte ne se recharge qu'en arrière-plan, et jamais pendant
  // un travail en cours : le pilote du Live qui verrouille son téléphone, ou
  // un compte rendu commencé avant d'aller lire un message ailleurs.
  function canReload() {
    return !flutterFirstFrameSeen ||
      (document.visibilityState !== 'visible' && !userIsBusy());
  }

  function applyPendingDeploymentWhenSafe() {
    if (!pendingDeploymentVersion || !canReload()) return false;
    var freshVersion = pendingDeploymentVersion;
    pendingDeploymentVersion = '';
    return navigateToDeploymentVersion(freshVersion);
  }

  // Préchargement : dès qu'une nouvelle version est repérée pendant que
  // l'application est ouverte, son programme est téléchargé en arrière-plan.
  // Le service worker le garde (adresse versionnée, voir web/sw.js) : la
  // prochaine ouverture n'attend plus ce téléchargement.
  var prefetchedProgramVersion = '';
  function prefetchDeploymentProgram(freshVersion) {
    if (!freshVersion || freshVersion === prefetchedProgramVersion) return;
    if (!('serviceWorker' in navigator) || !navigator.serviceWorker.controller) {
      return;
    }
    prefetchedProgramVersion = freshVersion;
    try {
      var programUrl = new URL(
        'main.dart.js?v=' + encodeURIComponent(freshVersion),
        document.baseURI
      );
      fetch(programUrl.toString()).catch(function () {
        prefetchedProgramVersion = '';
      });
    } catch (_) {
      prefetchedProgramVersion = '';
    }
  }

  function scheduleDeploymentVersion(freshVersion) {
    pendingDeploymentVersion = freshVersion;
    prefetchDeploymentProgram(freshVersion);
    if (!flutterFirstFrameSeen || document.visibilityState !== 'visible') {
      applyPendingDeploymentWhenSafe();
      return;
    }
    if (window.asGrintaUpdate) {
      window.asGrintaUpdate.showStatus(
        'Mise à jour prête — automatique à la prochaine ouverture',
        true
      );
    }
  }

  async function checkDeploymentVersion() {
    if (deploymentCheckInFlight) return;
    deploymentCheckInFlight = true;
    try {
      var versionUrl = new URL('build_version.js', document.baseURI);
      versionUrl.searchParams.set('version-check', String(Date.now()));
      var response = await fetch(versionUrl.toString(), { cache: 'no-store' });
      if (!response.ok) return;

      var freshVersion = extractDeploymentVersion(await response.text());
      if (!freshVersion || freshVersion === asGrintaWebVersion) return;

      var currentUrl = new URL(window.location.href);
      if (currentUrl.searchParams.get(deploymentMarker) === freshVersion) {
        return;
      }
      scheduleDeploymentVersion(freshVersion);
    } catch (_) {
      // Une vérification de fraîcheur ne doit jamais bloquer le démarrage.
    } finally {
      deploymentCheckInFlight = false;
    }
  }

  clearCurrentDeploymentMarker();

  window.asGrintaUpdate = {
    _worker: null,
    _activationRequested: false,
    _indicator: null,
    _indicatorTimer: null,

    showStatus: function (message, autoHide) {
      if (!document.body) return;
      if (this._indicatorTimer) {
        clearTimeout(this._indicatorTimer);
        this._indicatorTimer = null;
      }

      var indicator = this._indicator;
      if (!indicator) {
        indicator = document.createElement('div');
        indicator.id = 'as-grinta-update-status';
        indicator.setAttribute('aria-live', 'polite');
        indicator.setAttribute('role', 'status');
        indicator.setAttribute('style', [
          'position:fixed', 'left:50%', 'bottom:calc(env(safe-area-inset-bottom, 0px) + 18px)',
          'transform:translateX(-50%)', 'z-index:2147483647',
          'max-width:calc(100% - 32px)', 'width:max-content',
          'background:rgba(4,18,36,.94)', 'color:#fff',
          'font:600 13px/1.35 -apple-system,BlinkMacSystemFont,system-ui,sans-serif',
          'padding:9px 13px', 'border-radius:999px', 'text-align:center',
          'box-shadow:0 4px 18px rgba(0,0,0,.24)', 'pointer-events:none'
        ].join(';'));
        document.body.appendChild(indicator);
        this._indicator = indicator;
      }

      indicator.textContent = message;
      var self = this;
      if (autoHide) {
        this._indicatorTimer = setTimeout(function () {
          self.hideStatus();
        }, 4500);
      } else {
        // Garde-fou : si la page ne s'est toujours pas rechargée après 20 s,
        // la pastille ne reste pas collée à l'écran et un nouvel essai
        // redevient possible.
        this._indicatorTimer = setTimeout(function () {
          self._activationRequested = false;
          self.hideStatus();
        }, 20000);
      }
    },

    hideStatus: function () {
      if (this._indicatorTimer) {
        clearTimeout(this._indicatorTimer);
        this._indicatorTimer = null;
      }
      if (this._indicator && this._indicator.parentNode) {
        this._indicator.parentNode.removeChild(this._indicator);
      }
      this._indicator = null;
    },

    activate: function () {
      if (!this._worker || this._activationRequested) return;
      this._activationRequested = true;
      if (document.visibilityState === 'visible') {
        this.showStatus('Mise à jour de l’application…', false);
      }
      this._worker.postMessage({ type: 'SKIP_WAITING' });
      // Si le nouveau programme ne prend pas la main (message resté sans
      // effet, ancien service worker déjà remplacé), la pastille restait
      // collée et il fallait quitter l'appli. On force alors le rechargement
      // propre, comme le bouton Mise à jour.
      setTimeout(function () {
        if (updateNavigationInProgress) return;
        hardReloadTo(pendingDeploymentVersion || asGrintaWebVersion);
      }, 4000);
    },

    prepare: function (worker) {
      if (!worker || !navigator.serviceWorker.controller) return;
      this._worker = worker;
      this._activationRequested = false;

      // Au démarrage ou lorsque l’app est déjà en arrière-plan, la nouvelle
      // version prend la main immédiatement. Une app déjà utilisée reste en
      // place jusqu’à ce qu’elle passe en arrière-plan afin de ne pas couper
      // une saisie ou une action métier en cours.
      if (canReload()) {
        this.activate();
        return;
      }

      this.showStatus(
        'Mise à jour prête — automatique à la prochaine ouverture',
        true
      );
    },

    // Bouton « Mise à jour » de l'appli : vrai si une nouvelle version a été
    // repérée (page ou service worker) et attend d'être appliquée.
    isReady: function () {
      return !!pendingDeploymentVersion ||
        (!!this._worker && !this._activationRequested);
    },

    // Appui sur le bouton : applique tout de suite, sans attendre la
    // prochaine ouverture. Rend 'applying' (la page va se recharger),
    // 'current' (déjà à jour) ou 'offline' (impossible de vérifier).
    //
    // On interroge toujours le serveur : l'état gardé en mémoire peut être
    // périmé (application restée ouverte longtemps, iPhone qui fige la page).
    // Le rechargement efface d'abord les copies gardées sur l'appareil puis
    // vérifie qu'il a bien eu lieu, avec un repli si la page reste figée
    // (constaté sur iPhone : le bouton ne faisait rien, il fallait quitter
    // l'appli).
    applyNow: async function () {
      if (updateNavigationInProgress) return 'applying';
      var fresh = '';
      var reachable = false;
      try {
        var url = new URL('build_version.js', document.baseURI);
        url.searchParams.set('version-check', String(Date.now()));
        var response = await fetch(url.toString(), { cache: 'no-store' });
        if (response.ok) {
          reachable = true;
          fresh = extractDeploymentVersion(await response.text());
        }
      } catch (_) {}
      if (!fresh && pendingDeploymentVersion) fresh = pendingDeploymentVersion;
      if (fresh && fresh !== asGrintaWebVersion) {
        pendingDeploymentVersion = '';
        hardReloadTo(fresh);
        return 'applying';
      }
      if (this._worker && !this._activationRequested) {
        this.activate();
        // Le service worker aurait dû recharger la page ; sinon, on force.
        setTimeout(function () {
          if (!updateNavigationInProgress) hardReloadTo(asGrintaWebVersion);
        }, 3000);
        return 'applying';
      }
      return reachable ? 'current' : 'offline';
    },

    activateWhenSafe: function () {
      if (!this._worker || this._activationRequested) return;
      if (canReload()) this.activate();
    }
  };

  checkDeploymentVersion();
  setInterval(checkDeploymentVersion, deploymentCheckIntervalMs);
  var hiddenSince = 0;
  // Une saisie pas encore enregistrée : l'appli répond elle-même
  // (asGrintaUnsavedChanges, voir lib/app/router/browser_history_web.dart).
  function hasUnsavedChanges() {
    try {
      return !!window.asGrintaUnsavedChanges && !!window.asGrintaUnsavedChanges();
    } catch (_) {
      return false;
    }
  }
  // Vrai quand recharger la page ferait perdre un travail en cours : le pilote
  // du Live (asGrintaKeepOpen, posé par l'appli) ou une saisie.
  function userIsBusy() {
    if (window.asGrintaKeepOpen === true || hasUnsavedChanges()) return true;
    var el = document.activeElement;
    if (!el) return false;
    var tag = (el.tagName || '').toUpperCase();
    return tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT' ||
      el.isContentEditable === true;
  }
  document.addEventListener('visibilitychange', function () {
    if (document.visibilityState === 'visible') {
      checkDeploymentVersion();
      // Retour dans l'appli après un moment : une mise à jour restée en
      // attente s'applique maintenant, sans avoir à quitter puis revenir.
      if (hiddenSince && Date.now() - hiddenSince > 5000 &&
          !userIsBusy() && window.asGrintaUpdate.isReady()) {
        window.asGrintaUpdate.applyNow();
      }
      hiddenSince = 0;
      return;
    }
    hiddenSince = Date.now();
    if (applyPendingDeploymentWhenSafe()) return;
    window.asGrintaUpdate.activateWhenSafe();
  });
  window.addEventListener('pagehide', function () {
    if (applyPendingDeploymentWhenSafe()) return;
    window.asGrintaUpdate.activateWhenSafe();
  });
  // Page rechargée ou onglet fermé pendant une saisie : le navigateur demande
  // confirmation.
  window.addEventListener('beforeunload', function (event) {
    if (!updateNavigationInProgress && hasUnsavedChanges()) {
      event.preventDefault();
      event.returnValue = true;
    }
  });

  function installServiceWorker() {
    navigator.serviceWorker.register(
      'sw.js?v=' + encodeURIComponent(asGrintaWebVersion),
      { updateViaCache: 'none' }
    ).then(function (registration) {
      if (!registration) return;

      function considerWorker(worker) {
        if (!worker || !navigator.serviceWorker.controller) return;
        window.asGrintaUpdate.prepare(worker);
      }

      function refreshRegistration() {
        registration.update().then(function () {
          considerWorker(registration.waiting);
        }).catch(function () {});
      }

      considerWorker(registration.waiting);
      registration.addEventListener('updatefound', function () {
        var incoming = registration.installing;
        if (!incoming) return;
        incoming.addEventListener('statechange', function () {
          if (incoming.state === 'installed') considerWorker(incoming);
        });
      });

      refreshRegistration();
      setInterval(refreshRegistration, 300000);
      document.addEventListener('visibilitychange', function () {
        if (document.visibilityState === 'visible') refreshRegistration();
      });
    }).catch(function () {});
  }

  if ('serviceWorker' in navigator) {
    // Toute première ouverture : l'installation télécharge les icônes et, sur
    // certains téléphones, une seconde fois tout le programme. Elle attend que
    // l'appli soit affichée, au lieu de prendre la place de ce que la personne
    // attend. Aux ouvertures suivantes, la vérification reste immédiate.
    if (navigator.serviceWorker.controller) {
      installServiceWorker();
    } else {
      window.addEventListener('flutter-first-frame', function () {
        setTimeout(installServiceWorker, 4000);
      }, { once: true });
    }

    // Première installation : la page n'avait pas encore de service worker,
    // il en prend simplement le contrôle. Elle est déjà à jour, la recharger
    // relançait tout le démarrage et retéléchargeait le programme. Seul un
    // changement de version (un service worker en remplace un autre) recharge.
    var hadController = !!navigator.serviceWorker.controller;
    var refreshing = false;
    navigator.serviceWorker.addEventListener('controllerchange', function () {
      if (!hadController) {
        hadController = true;
        return;
      }
      if (refreshing || updateNavigationInProgress) return;
      // Version installée depuis une autre fenêtre : elle attend ici la fin du
      // travail en cours.
      if (userIsBusy()) {
        checkDeploymentVersion();
        return;
      }
      refreshing = true;
      window.location.reload();
    });
  }

  // Installation en un geste (Chrome sur Android) : le navigateur annonce
  // qu'il peut installer l'appli ; on garde l'annonce pour le bouton
  // « Installer maintenant » du guide.
  var deferredInstallPrompt = null;
  window.addEventListener('beforeinstallprompt', function (event) {
    event.preventDefault();
    deferredInstallPrompt = event;
  });
  window.addEventListener('appinstalled', function () {
    deferredInstallPrompt = null;
  });

  window.asGrintaPush = {
    canPromptInstall: function () {
      return deferredInstallPrompt !== null;
    },
    promptInstall: async function () {
      if (!deferredInstallPrompt) return 'unavailable';
      var prompt = deferredInstallPrompt;
      deferredInstallPrompt = null;
      prompt.prompt();
      var choice = await prompt.userChoice;
      return choice && choice.outcome === 'accepted' ? 'accepted' : 'dismissed';
    },
    support: function () {
      return 'serviceWorker' in navigator && 'PushManager' in window && 'Notification' in window;
    },
    permission: function () {
      return 'Notification' in window ? Notification.permission : 'unsupported';
    },
    // Clé d'envoi (VAPID, base64url) en octets.
    vapidKeyBytes: function (vapidKey) {
      const padding = '='.repeat((4 - (vapidKey.length % 4)) % 4);
      const base64 = (vapidKey + padding).replace(/-/g, '+').replace(/_/g, '/');
      const raw = atob(base64);
      return Uint8Array.from(Array.from(raw, function (c) { return c.charCodeAt(0); }));
    },
    // Vrai si l'abonnement a été créé avec une autre clé que celle du
    // serveur : le service du téléphone refuse alors tous les envois.
    keyDiffers: function (subscription, key) {
      const current = subscription && subscription.options
        ? subscription.options.applicationServerKey
        : null;
      if (!current) return false;
      const bytes = new Uint8Array(current);
      if (bytes.length !== key.length) return true;
      for (let i = 0; i < bytes.length; i++) {
        if (bytes[i] !== key[i]) return true;
      }
      return false;
    },
    // 'none' sans abonnement, 'match' ou 'mismatch' selon sa clé d'envoi.
    keyStatus: async function (vapidKey) {
      if (!window.asGrintaPush.support()) return 'none';
      const registration = await navigator.serviceWorker.getRegistration();
      if (!registration) return 'none';
      const subscription = await registration.pushManager.getSubscription();
      if (!subscription) return 'none';
      const key = window.asGrintaPush.vapidKeyBytes(vapidKey);
      return window.asGrintaPush.keyDiffers(subscription, key) ? 'mismatch' : 'match';
    },
    subscribe: async function (vapidKey) {
      if (!window.asGrintaPush.support()) return '';
      const permission = await Notification.requestPermission();
      if (permission !== 'granted') return '';
      const registration = await navigator.serviceWorker.ready;
      const key = window.asGrintaPush.vapidKeyBytes(vapidKey);
      // Un abonnement créé avec une ancienne clé empêche d'en créer un
      // nouveau (InvalidStateError) et ne reçoit plus rien : on le retire.
      const existing = await registration.pushManager.getSubscription();
      if (existing && window.asGrintaPush.keyDiffers(existing, key)) {
        await existing.unsubscribe();
      }
      const subscription = await registration.pushManager.subscribe({
        userVisibleOnly: true,
        applicationServerKey: key,
      });
      return JSON.stringify(subscription.toJSON());
    },
    current: async function () {
      if (!window.asGrintaPush.support()) return '';
      const registration = await navigator.serviceWorker.getRegistration();
      if (!registration) return '';
      const subscription = await registration.pushManager.getSubscription();
      return subscription ? JSON.stringify(subscription.toJSON()) : '';
    },
    unsubscribe: async function () {
      if (!window.asGrintaPush.support()) return '';
      const registration = await navigator.serviceWorker.getRegistration();
      if (!registration) return '';
      const subscription = await registration.pushManager.getSubscription();
      if (!subscription) return '';
      const json = JSON.stringify(subscription.toJSON());
      await subscription.unsubscribe();
      return json;
    },
    // Accusés d'affichage notés par le service worker (web/sw.js). Ils sont
    // lus, envoyés au serveur, puis oubliés un par un : un accusé arrivé
    // pendant l'envoi au serveur reste pour la fois suivante.
    receipts: async function () {
      try {
        const cache = await caches.open('as-grinta-push-receipts');
        const registration = await navigator.serviceWorker.getRegistration();
        if (!registration) return '[]';
        const stored = await cache.match(
          new URL('asg-push-receipts', registration.scope).href
        );
        if (!stored) return '[]';
        const parsed = JSON.parse(await stored.text());
        return JSON.stringify(Array.isArray(parsed) ? parsed : []);
      } catch (_) {
        return '[]';
      }
    },
    forgetReceipts: async function (sentJson) {
      try {
        const sent = JSON.parse(sentJson);
        if (!Array.isArray(sent) || sent.length === 0) return;
        const done = new Set(sent.map(function (r) { return r.tag + '|' + r.at; }));
        const cache = await caches.open('as-grinta-push-receipts');
        const registration = await navigator.serviceWorker.getRegistration();
        if (!registration) return;
        const key = new URL('asg-push-receipts', registration.scope).href;
        const removeSent = async function () {
          const stored = await cache.match(key);
          if (!stored) return;
          const parsed = JSON.parse(await stored.text());
          const left = (Array.isArray(parsed) ? parsed : []).filter(function (r) {
            return !done.has(r.tag + '|' + r.at);
          });
          await cache.put(key, new Response(JSON.stringify(left)));
        };
        if (navigator.locks) {
          await navigator.locks.request('as-grinta-push-receipts', removeSent);
        } else {
          await removeSent();
        }
      } catch (_) {}
    },
    // Pastille de l'icône : le nombre de notifications non lues, le même que
    // la cloche de l'application. Zéro l'efface. Le service worker la met
    // aussi à jour à chaque notification reçue (web/sw.js).
    setBadge: async function (count) {
      try {
        if (Number.isInteger(count) && count > 0) {
          if (typeof navigator.setAppBadge === 'function') {
            await navigator.setAppBadge(count);
          }
        } else if (typeof navigator.clearAppBadge === 'function') {
          await navigator.clearAppBadge();
        }
      } catch (_) {}
    },
    // Notification reçue pendant que l'application est ouverte : la cloche
    // se met à jour sans attendre. Un seul abonné, remplacé à chaque appel.
    onReceived: function (callback) {
      pushReceivedCallback = typeof callback === 'function' ? callback : null;
    },
  };

  var pushReceivedCallback = null;
  if ('serviceWorker' in navigator) {
    navigator.serviceWorker.addEventListener('message', function (event) {
      if (event.data && event.data.type === 'ASG_UNSAVED_CHANGES') {
        event.ports[0].postMessage(userIsBusy());
        return;
      }
      if (!event.data || event.data.type !== 'ASG_PUSH_RECEIVED') return;
      if (!pushReceivedCallback) return;
      try {
        pushReceivedCallback();
      } catch (_) {}
    });
  }

  // Sélecteur dédié aux images de badges. On écoute uniquement l'événement
  // "change" du vrai input HTML : sur Safari/iOS en PWA, le chemin générique
  // d'image_picker peut interpréter le retour du sélecteur comme une annulation
  // avant que le fichier choisi ne soit remonté à Flutter.
  //
  // Fermer le sélecteur sans choisir d'image ne déclenche pas "change". On
  // écoute donc aussi "cancel" (navigateurs récents) et, comme filet, une
  // nouvelle ouverture termine la précédente : sans cela la promesse restait
  // en attente pour toujours et l'écran de recadrage se figeait.
  var pendingBadgeImagePick = null;
  window.asGrintaBadgeImage = {
    pick: function () {
      if (pendingBadgeImagePick) pendingBadgeImagePick('');
      return new Promise(function (resolve) {
        var input = document.createElement('input');
        input.type = 'file';
        input.accept = 'image/*';
        input.style.position = 'fixed';
        input.style.left = '-10000px';
        input.style.top = '-10000px';
        input.setAttribute('aria-hidden', 'true');
        document.body.appendChild(input);

        var finished = false;
        function finish(value) {
          if (finished) return;
          finished = true;
          if (pendingBadgeImagePick === finish) pendingBadgeImagePick = null;
          input.remove();
          resolve(value || '');
        }
        pendingBadgeImagePick = finish;

        input.addEventListener('cancel', function () { finish(''); }, { once: true });

        input.addEventListener('change', function () {
          var file = input.files && input.files.length ? input.files[0] : null;
          if (!file) {
            finish('');
            return;
          }

          var reader = new FileReader();
          reader.addEventListener('load', function () {
            finish(typeof reader.result === 'string' ? reader.result : '');
          }, { once: true });
          reader.addEventListener('error', function () { finish(''); }, { once: true });
          reader.readAsDataURL(file);
        }, { once: true });

        input.click();
      });
    },
  };

  // Écran de démarrage HTML : il occupe l'attente avant que Flutter n'affiche
  // sa première image. Sans lui, le premier chargement laisse une page vide.
  var splashStalledTimer = null;
  var splashDismissed = false;

  function dismissSplash() {
    if (splashDismissed) return;
    splashDismissed = true;
    if (splashStalledTimer) {
      clearTimeout(splashStalledTimer);
      splashStalledTimer = null;
    }
    var splash = document.getElementById('asg-splash');
    if (!splash) return;
    splash.classList.add('asg-splash-out');
    setTimeout(function () {
      if (splash.parentNode) splash.parentNode.removeChild(splash);
    }, 400);
  }

  function showSplashStalled() {
    splashStalledTimer = null;
    var inner = document.querySelector('#asg-splash .asg-splash-inner');
    if (splashDismissed || !inner || document.querySelector('.asg-stalled')) return;

    var block = document.createElement('div');
    block.className = 'asg-stalled';
    block.setAttribute('role', 'alert');

    // Une première ouverture sur un réseau faible prend 20 s environ (3 Mo
    // à télécharger, mesuré en novembre 2026). Proposer « Recharger » dès
    // 15 s faisait tout recommencer : on rassure d'abord, et le bouton
    // n'apparaît qu'après 45 s.
    var text = document.createElement('p');
    text.style.margin = '0';
    text.textContent = 'Première ouverture : l’appli se télécharge. Sur un ' +
      'réseau lent, cela peut prendre jusqu’à une minute.';

    block.appendChild(text);
    inner.appendChild(block);

    splashStalledTimer = setTimeout(function () {
      splashStalledTimer = null;
      if (splashDismissed) return;
      text.textContent = 'Le chargement prend plus de temps que d’habitude.';
      var retry = document.createElement('button');
      retry.type = 'button';
      retry.textContent = 'Recharger';
      retry.addEventListener('click', function () {
        window.location.reload();
      });
      block.appendChild(retry);
    }, 30000);
  }

  // Hors ligne avant le premier affichage : on le dit, au lieu de laisser
  // le logo tourner sans fin, et le démarrage repart seul au retour du
  // réseau (sans fermer l'onglet ni rouvrir l'appli).
  function showSplashOffline() {
    if (splashDismissed) return;
    var inner = document.querySelector('#asg-splash .asg-splash-inner');
    if (!inner) return;
    var block = document.querySelector('.asg-stalled');
    if (block) block.parentNode.removeChild(block);
    if (splashStalledTimer) {
      clearTimeout(splashStalledTimer);
      splashStalledTimer = null;
    }
    block = document.createElement('div');
    block.className = 'asg-stalled';
    block.setAttribute('role', 'alert');
    var text = document.createElement('p');
    text.style.margin = '0';
    text.textContent = 'Pas de connexion internet. L’appli démarrera ' +
      'toute seule dès le retour du réseau.';
    block.appendChild(text);
    inner.appendChild(block);
  }

  function restartBootWhenOnline() {
    if (flutterFirstFrameSeen || updateNavigationInProgress) return;
    window.location.reload();
  }
  window.addEventListener('online', restartBootWhenOnline);

  // Après le premier affichage, le service worker garde tous les fichiers
  // que ce démarrage a chargés (web/sw.js) : le prochain démarrage sans
  // réseau les retrouve sur le téléphone.
  function keepBootFilesForOffline() {
    if (!('serviceWorker' in navigator) || !window.performance ||
        typeof performance.getEntriesByType !== 'function') {
      return;
    }
    navigator.serviceWorker.ready.then(function (registration) {
      var worker = registration && registration.active;
      if (!worker) return;
      var urls = [];
      performance.getEntriesByType('resource').forEach(function (entry) {
        if (entry && typeof entry.name === 'string') urls.push(entry.name);
      });
      worker.postMessage({
        type: 'ASG_KEEP_BOOT_FILES',
        version: asGrintaWebVersion,
        urls: urls
      });
    }).catch(function () {});
  }

  window.addEventListener('flutter-first-frame', function () {
    flutterFirstFrameSeen = true;
    dismissSplash();
    // La pastille « Mise à jour… » affichée pendant le logo ne doit pas
    // rester sur l'écran de l'appli.
    if (!updateNavigationInProgress) window.asGrintaUpdate.hideStatus();
    // Laisse d'abord passer les polices et images demandées juste après
    // le premier affichage.
    setTimeout(keepBootFilesForOffline, 5000);
  });
  splashStalledTimer = setTimeout(function () {
    if (navigator.onLine === false) {
      showSplashOffline();
    } else {
      showSplashStalled();
    }
  }, 15000);
  window.addEventListener('offline', function () {
    if (!flutterFirstFrameSeen) showSplashOffline();
  });
  if (navigator.onLine === false) {
    // Le démarrage peut réussir depuis le téléphone : on attend un peu
    // avant d'annoncer l'absence de réseau.
    setTimeout(function () {
      if (!flutterFirstFrameSeen && navigator.onLine === false) {
        showSplashOffline();
      }
    }, 4000);
  }

  var bootstrap = document.createElement('script');
  bootstrap.src = 'flutter_bootstrap.js?v=' + encodeURIComponent(asGrintaWebVersion);
  bootstrap.async = true;
  bootstrap.addEventListener('error', function () {
    if (navigator.onLine === false) showSplashOffline();
  });
  document.body.appendChild(bootstrap);
})();
