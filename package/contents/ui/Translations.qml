// SPDX-FileCopyrightText: 2025 izll
// SPDX-FileCopyrightText: 2026 Fabian Drywa
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick

QtObject {
    id: translations

    property string currentLanguage: "auto"
    property int version: 0

    onCurrentLanguageChanged: {
        version++
    }

    readonly property var supportedLanguageValues: [
        "auto", "en_US", "de_DE", "hu_HU", "fr_FR", "es_ES",
        "it_IT", "pt_BR", "ru_RU", "pl_PL", "nl_NL", "tr_TR",
        "ja_JP", "ko_KR", "zh_CN", "zh_TW"
    ]

    readonly property var strings: ({
        "en_US": {
            "Antigravity Usage": "Antigravity Usage",
            "General": "General",
            "Panel": "Panel",
            "Popup": "Popup",
            "Source": "Source",
            "Gemini Models": "Gemini Models",
            "5-Hour Window": "5-Hour Window",
            "5h": "5h",
            "Weekly Window": "Weekly Window",
            "7d": "7d",
            "Other Gemini Pools": "Other Gemini Pools",
            "7-Day Trend": "7-Day Trend",
            "remaining": "remaining",
            "left": "left",
            "used": "used",
            "Resets:": "Resets:",
            "resets in": "resets in",
            "Resets in {duration}": "Resets in {duration}",
            "d": "d",
            "h": "h",
            "m": "m",
            "No quota data yet": "No quota data yet",
            "Click Refresh to load Gemini quota usage.": "Click Refresh to load Gemini quota usage.",
            "Click to open and refresh Gemini quota usage": "Click to open and refresh Gemini quota usage",
            "No trend data yet": "No trend data yet",
            "Not available": "Not available",
            "Manual refresh": "Manual refresh",
            "Refresh": "Refresh",
            "Refreshing...": "Refreshing...",
            "Loading...": "Loading...",
            "Last updated": "Last updated",
            "Updated:": "Updated:",
            "Updated {duration} ago": "Updated {duration} ago",
            "just now": "just now",
            "Stale": "Stale",
            "Showing cached data": "Showing cached data",
            "Source:": "Source:",
            "Language:": "Language:",
            "System default": "System default",
            "Refresh behavior": "Refresh behavior",
            "Refresh mode:": "Refresh mode:",
            "Auto-refresh (opt-in)": "Auto-refresh (opt-in)",
            "Manual on-click refresh is active by default.": "Manual on-click refresh is active by default.",
            "Refresh interval:": "Refresh interval:",
            "minutes": "minutes",
            "Consumer ToS notice: Automated background polling is not officially supported on consumer Google AI Pro plans (Google AI Developers Forum #203369). Manual on-click refresh or passive local snapshot mode is recommended.": "Consumer ToS notice: Automated background polling is not officially supported on consumer Google AI Pro plans (Google AI Developers Forum #203369). Manual on-click refresh or passive local snapshot mode is recommended.",
            "These options apply only when the widget is in a panel.": "These options apply only when the widget is in a panel.",
            "Panel display": "Panel display",
            "Style:": "Style:",
            "Ring": "Ring",
            "Text": "Text",
            "Bar": "Bar",
            "Show in panel:": "Show in panel:",
            "Metrics scale:": "Metrics scale:",
            "Display": "Display",
            "Percentages:": "Percentages:",
            "Show remaining instead of used": "Show remaining instead of used",
            "Colors:": "Colors:",
            "Time-proportional warnings": "Time-proportional warnings",
            "Ring center:": "Ring center:",
            "Percent": "Percent",
            "Logo": "Logo",
            "Logo + %": "Logo + %",
            "Window labels:": "Window labels:",
            "Show 5h/7d labels": "Show 5h/7d labels",
            "Popup display": "Popup display",
            "Popup style:": "Popup style:",
            "Card": "Card",
            "Classic": "Classic",
            "Sections": "Sections",
            "Other Gemini Pools:": "Other Gemini Pools:",
            "Show other Gemini pools when available": "Show other Gemini pools when available",
            "7-Day Trend:": "7-Day Trend:",
            "Show 7-day usage trend chart": "Show 7-day usage trend chart",
            "Footer:": "Footer:",
            "Show data source and last-updated time": "Show data source and last-updated time",
            "Data source": "Data source",
            "Source mode:": "Source mode:",
            "Official agy CLI": "Official agy CLI",
            "Passive local snapshot file": "Passive local snapshot file",
            "Snapshot path:": "Snapshot path:",
            "Leave empty to use the default path (~/.cache/plasma-antigravity-usage/usage.json).": "Leave empty to use the default path (~/.cache/plasma-antigravity-usage/usage.json).",
            "Passive snapshot setup": "Passive snapshot setup",
            "To update the passive snapshot file manually or from your own script, run:": "To update the passive snapshot file manually or from your own script, run:",
            "Privacy & scope": "Privacy & scope",
            "This widget reads only official agy CLI output or your chosen local snapshot file. It never reads, stores, or transmits OAuth tokens or account credentials.": "This widget reads only official agy CLI output or your chosen local snapshot file. It never reads, stores, or transmits OAuth tokens or account credentials.",
            "Only Gemini quota pools are shown; other model families are ignored.": "Only Gemini quota pools are shown; other model families are ignored.",
            "agy CLI not found": "agy CLI not found",
            "Install the official agy CLI and ensure it is on your PATH, or switch to Passive local snapshot mode in Source settings.": "Install the official agy CLI and ensure it is on your PATH, or switch to Passive local snapshot mode in Source settings.",
            "Not signed in": "Not signed in",
            "Sign in to the official agy CLI in a terminal, then click Refresh.": "Sign in to the official agy CLI in a terminal, then click Refresh.",
            "Request timed out": "Request timed out",
            "The agy CLI did not finish in time. Click Refresh to try again, or switch to Passive local snapshot mode.": "The agy CLI did not finish in time. Click Refresh to try again, or switch to Passive local snapshot mode.",
            "Snapshot file not found": "Snapshot file not found",
            "Create the snapshot file with 'mkdir -p ~/.cache/plasma-antigravity-usage && agy usage --json > ~/.cache/plasma-antigravity-usage/usage.json' or check the path in Source settings.": "Create the snapshot file with 'mkdir -p ~/.cache/plasma-antigravity-usage && agy usage --json > ~/.cache/plasma-antigravity-usage/usage.json' or check the path in Source settings.",
            "Output too large": "Output too large",
            "The quota output exceeded the safety size limit. Check your agy CLI output or snapshot file.": "The quota output exceeded the safety size limit. Check your agy CLI output or snapshot file.",
            "Could not read quota data": "Could not read quota data",
            "The output format was not recognized. Update the agy CLI or verify your snapshot JSON file.": "The output format was not recognized. Update the agy CLI or verify your snapshot JSON file.",
            "No Gemini quota pools found": "No Gemini quota pools found",
            "No Gemini quota entries were present in the output. Non-Gemini model pools are intentionally ignored.": "No Gemini quota entries were present in the output. Non-Gemini model pools are intentionally ignored.",
            "Python 3 not found": "Python 3 not found",
            "Install python3 so the fetcher script can normalize quota output.": "Install python3 so the fetcher script can normalize quota output.",
            "Refresh failed": "Refresh failed",
            "The fetcher exited with an error. Click Refresh to retry or check Source settings.": "The fetcher exited with an error. Click Refresh to retry or check Source settings.",
            "No usage data returned": "No usage data returned",
            "The data source returned empty output. Click Refresh to try again.": "The data source returned empty output. Click Refresh to try again.",
            "Fetcher script not found": "Fetcher script not found",
            "Reinstall the Antigravity Usage widget so fetch_usage.sh is available.": "Reinstall the Antigravity Usage widget so fetch_usage.sh is available."
        },
        "de_DE": {
            "Antigravity Usage": "Antigravity Usage",
            "General": "Allgemein",
            "Panel": "Leiste",
            "Popup": "Popup",
            "Source": "Quelle",
            "Gemini Models": "Gemini-Modelle",
            "5-Hour Window": "5-Stunden-Fenster",
            "5h": "5h",
            "Weekly Window": "Wochenfenster",
            "7d": "7d",
            "Other Gemini Pools": "Weitere Gemini-Kontingente",
            "7-Day Trend": "7-Tage-Trend",
            "remaining": "verbleibend",
            "left": "übrig",
            "used": "verbraucht",
            "Resets:": "Setzt zurück:",
            "resets in": "setzt zurück in",
            "Resets in {duration}": "Setzt zurück in {duration}",
            "d": "T",
            "h": "Std",
            "m": "Min",
            "No quota data yet": "Noch keine Kontingentdaten",
            "Click Refresh to load Gemini quota usage.": "Klicken Sie auf Aktualisieren, um die Gemini-Nutzung zu laden.",
            "Click to open and refresh Gemini quota usage": "Klicken, um die Gemini-Kontingentnutzung zu öffnen und zu aktualisieren",
            "No trend data yet": "Noch keine Trenddaten",
            "Not available": "Nicht verfügbar",
            "Manual refresh": "Manuelle Aktualisierung",
            "Refresh": "Aktualisieren",
            "Refreshing...": "Aktualisiere...",
            "Loading...": "Laden...",
            "Last updated": "Zuletzt aktualisiert",
            "Updated:": "Aktualisiert:",
            "Updated {duration} ago": "Vor {duration} aktualisiert",
            "just now": "gerade eben",
            "Stale": "Veraltet",
            "Showing cached data": "Zwischengespeicherte Daten werden angezeigt",
            "Source:": "Quelle:",
            "Language:": "Sprache:",
            "System default": "Systemstandard",
            "Refresh behavior": "Aktualisierungsverhalten",
            "Refresh mode:": "Aktualisierungsmodus:",
            "Auto-refresh (opt-in)": "Automatische Aktualisierung (optional)",
            "Manual on-click refresh is active by default.": "Standardmäßig wird nur manuell per Klick aktualisiert.",
            "Refresh interval:": "Aktualisierungsintervall:",
            "minutes": "Minuten",
            "Consumer ToS notice: Automated background polling is not officially supported on consumer Google AI Pro plans (Google AI Developers Forum #203369). Manual on-click refresh or passive local snapshot mode is recommended.": "Hinweis zu den Nutzungsbedingungen: Automatisches Abfragen im Hintergrund wird bei privaten Google-AI-Pro-Tarifen nicht offiziell unterstützt (Google AI Developers Forum #203369). Manuelles Aktualisieren per Klick oder der passive lokale Snapshot-Modus wird empfohlen.",
            "These options apply only when the widget is in a panel.": "Diese Optionen gelten nur, wenn sich das Widget in einer Leiste befindet.",
            "Panel display": "Leistenanzeige",
            "Style:": "Stil:",
            "Ring": "Ring",
            "Text": "Text",
            "Bar": "Balken",
            "Show in panel:": "In Leiste anzeigen:",
            "Metrics scale:": "Skalierung:",
            "Display": "Anzeige",
            "Percentages:": "Prozentwerte:",
            "Show remaining instead of used": "Verbleibend statt verbraucht anzeigen",
            "Colors:": "Farben:",
            "Time-proportional warnings": "Zeitproportionale Warnfarben",
            "Ring center:": "Ringmitte:",
            "Percent": "Prozent",
            "Logo": "Logo",
            "Logo + %": "Logo + %",
            "Window labels:": "Fensterbeschriftungen:",
            "Show 5h/7d labels": "5h/7d-Beschriftungen anzeigen",
            "Popup display": "Popup-Anzeige",
            "Popup style:": "Popup-Stil:",
            "Card": "Karte",
            "Classic": "Klassisch",
            "Sections": "Abschnitte",
            "Other Gemini Pools:": "Weitere Gemini-Kontingente:",
            "Show other Gemini pools when available": "Weitere Gemini-Kontingente anzeigen, sofern verfügbar",
            "7-Day Trend:": "7-Tage-Trend:",
            "Show 7-day usage trend chart": "7-Tage-Nutzungstrend anzeigen",
            "Footer:": "Fußzeile:",
            "Show data source and last-updated time": "Datenquelle und letzten Aktualisierungszeitpunkt anzeigen",
            "Data source": "Datenquelle",
            "Source mode:": "Datenquellenmodus:",
            "Official agy CLI": "Offizielle agy-CLI",
            "Passive local snapshot file": "Passive lokale Snapshot-Datei",
            "Snapshot path:": "Snapshot-Pfad:",
            "Leave empty to use the default path (~/.cache/plasma-antigravity-usage/usage.json).": "Leer lassen, um den Standardpfad (~/.cache/plasma-antigravity-usage/usage.json) zu verwenden.",
            "Passive snapshot setup": "Einrichtung des passiven Snapshots",
            "To update the passive snapshot file manually or from your own script, run:": "Um die passive Snapshot-Datei manuell oder über ein eigenes Skript zu aktualisieren, führen Sie folgenden Befehl aus:",
            "Privacy & scope": "Datenschutz & Funktionsumfang",
            "This widget reads only official agy CLI output or your chosen local snapshot file. It never reads, stores, or transmits OAuth tokens or account credentials.": "Dieses Widget liest ausschließlich die Ausgabe der offiziellen agy-CLI oder Ihre gewählte lokale Snapshot-Datei. Es liest, speichert oder überträgt niemals OAuth-Tokens oder Kontodaten.",
            "Only Gemini quota pools are shown; other model families are ignored.": "Es werden ausschließlich Gemini-Kontingente angezeigt; andere Modellfamilien werden ignoriert.",
            "agy CLI not found": "agy-CLI nicht gefunden",
            "Install the official agy CLI and ensure it is on your PATH, or switch to Passive local snapshot mode in Source settings.": "Installieren Sie die offizielle agy-CLI und stellen Sie sicher, dass sie im PATH liegt, oder wechseln Sie in den Quelleneinstellungen zum passiven lokalen Snapshot-Modus.",
            "Not signed in": "Nicht angemeldet",
            "Sign in to the official agy CLI in a terminal, then click Refresh.": "Melden Sie sich im Terminal bei der offiziellen agy-CLI an und klicken Sie anschließend auf Aktualisieren.",
            "Request timed out": "Zeitüberschreitung bei der Abfrage",
            "The agy CLI did not finish in time. Click Refresh to try again, or switch to Passive local snapshot mode.": "Die agy-CLI hat nicht rechtzeitig geantwortet. Klicken Sie auf Aktualisieren für einen neuen Versuch oder wechseln Sie zum passiven lokalen Snapshot-Modus.",
            "Snapshot file not found": "Snapshot-Datei nicht gefunden",
            "Create the snapshot file with 'mkdir -p ~/.cache/plasma-antigravity-usage && agy usage --json > ~/.cache/plasma-antigravity-usage/usage.json' or check the path in Source settings.": "Erstellen Sie die Snapshot-Datei mit ‚mkdir -p ~/.cache/plasma-antigravity-usage && agy usage --json > ~/.cache/plasma-antigravity-usage/usage.json‘ oder prüfen Sie den Pfad in den Quelleneinstellungen.",
            "Output too large": "Ausgabe zu groß",
            "The quota output exceeded the safety size limit. Check your agy CLI output or snapshot file.": "Die Kontingentausgabe hat das Sicherheitslimit überschritten. Prüfen Sie die Ausgabe der agy-CLI oder Ihre Snapshot-Datei.",
            "Could not read quota data": "Kontingentdaten konnten nicht gelesen werden",
            "The output format was not recognized. Update the agy CLI or verify your snapshot JSON file.": "Das Ausgabeformat wurde nicht erkannt. Aktualisieren Sie die agy-CLI oder prüfen Sie Ihre Snapshot-JSON-Datei.",
            "No Gemini quota pools found": "Keine Gemini-Kontingente gefunden",
            "No Gemini quota entries were present in the output. Non-Gemini model pools are intentionally ignored.": "In der Ausgabe wurden keine Gemini-Kontingente gefunden. Nicht-Gemini-Modelle werden absichtlich ignoriert.",
            "Python 3 not found": "Python 3 nicht gefunden",
            "Install python3 so the fetcher script can normalize quota output.": "Installieren Sie python3, damit das Abrufskript die Kontingentausgabe verarbeiten kann.",
            "Refresh failed": "Aktualisierung fehlgeschlagen",
            "The fetcher exited with an error. Click Refresh to retry or check Source settings.": "Das Abrufskript wurde mit einem Fehler beendet. Klicken Sie auf Aktualisieren oder prüfen Sie die Quelleneinstellungen.",
            "No usage data returned": "Keine Nutzungsdaten erhalten",
            "The data source returned empty output. Click Refresh to try again.": "Die Datenquelle hat eine leere Ausgabe geliefert. Klicken Sie auf Aktualisieren für einen neuen Versuch.",
            "Fetcher script not found": "Abrufskript nicht gefunden",
            "Reinstall the Antigravity Usage widget so fetch_usage.sh is available.": "Installieren Sie das Widget Antigravity Usage neu, damit fetch_usage.sh verfügbar ist."
        },
        "hu_HU": {
            "General": "Általános",
            "Panel": "Panel",
            "Popup": "Felugró ablak",
            "7-Day Trend": "7 napos trend",
            "left": "maradt",
            "Resets:": "Visszaáll:",
            "resets in": "visszaáll",
            "d": "n",
            "h": "ó",
            "m": "p",
            "Refresh": "Frissítés",
            "Loading...": "Betöltés...",
            "Updated:": "Frissítve:",
            "Updated {duration} ago": "{duration} ezelőtt frissítve",
            "Language:": "Nyelv:",
            "System default": "Rendszer alapértelmezett",
            "Refresh interval:": "Frissítési gyakoriság:",
            "minutes": "perc",
            "These options apply only when the widget is in a panel.": "Ezek a beállítások csak akkor érvényesek, ha a widget panelen van.",
            "Panel display": "Panel megjelenítés",
            "Style:": "Stílus:",
            "Ring": "Gyűrű",
            "Text": "Szöveges",
            "Bar": "Sávdiagram",
            "Show in panel:": "Megjelenítés a panelen:",
            "Display": "Megjelenítés",
            "Percentages:": "Százalékok:",
            "Show remaining instead of used": "A hátralévőt mutassa a felhasznált helyett",
            "Colors:": "Színek:",
            "Time-proportional warnings": "Időarányos figyelmeztetések",
            "Ring center:": "Gyűrű közepe:",
            "Percent": "Százalék",
            "Logo": "Logó",
            "Logo + %": "Logó + %",
            "Window labels:": "Ablak feliratok:",
            "Popup style:": "Widget stílus:",
            "Card": "Kártya",
            "Classic": "Klasszikus",
            "Sections": "Szekciók",
            "Not signed in": "Nincs bejelentkezve"
        },
        "fr_FR": {
            "General": "Général",
            "Panel": "Panneau",
            "Popup": "Fenêtre contextuelle",
            "7-Day Trend": "Tendance 7 jours",
            "left": "restant",
            "Resets:": "Réinitialisation:",
            "resets in": "réinitialise dans",
            "d": "j",
            "h": "h",
            "m": "min",
            "Refresh": "Actualiser",
            "Loading...": "Chargement...",
            "Updated:": "Mis à jour:",
            "Updated {duration} ago": "Mis à jour il y a {duration}",
            "Language:": "Langue:",
            "System default": "Système par défaut",
            "Refresh interval:": "Intervalle de rafraîchissement:",
            "minutes": "minutes",
            "These options apply only when the widget is in a panel.": "Ces options ne s'appliquent que lorsque le widget est dans un panneau.",
            "Panel display": "Affichage du panneau",
            "Style:": "Style:",
            "Ring": "Anneau",
            "Text": "Texte",
            "Bar": "Barre",
            "Show in panel:": "Afficher dans le panneau:",
            "Display": "Affichage",
            "Percentages:": "Pourcentages :",
            "Show remaining instead of used": "Afficher le restant plutôt que l'utilisé",
            "Colors:": "Couleurs :",
            "Time-proportional warnings": "Avertissements proportionnels au temps",
            "Popup style:": "Style du widget :",
            "Card": "Carte",
            "Classic": "Classique",
            "Sections": "Sections",
            "Not signed in": "Non connecté"
        },
        "es_ES": {
            "General": "General",
            "Panel": "Panel",
            "Popup": "Ventana emergente",
            "7-Day Trend": "Tendencia 7 días",
            "left": "restante",
            "Resets:": "Se reinicia:",
            "resets in": "se reinicia en",
            "d": "d",
            "h": "h",
            "m": "min",
            "Refresh": "Actualizar",
            "Loading...": "Cargando...",
            "Updated:": "Actualizado:",
            "Updated {duration} ago": "Actualizado hace {duration}",
            "Language:": "Idioma:",
            "System default": "Predeterminado del sistema",
            "Refresh interval:": "Intervalo de actualización:",
            "minutes": "minutos",
            "These options apply only when the widget is in a panel.": "Estas opciones solo se aplican cuando el widget está en un panel.",
            "Panel display": "Visualización del panel",
            "Style:": "Estilo:",
            "Ring": "Anillo",
            "Text": "Texto",
            "Bar": "Barra",
            "Show in panel:": "Mostrar en el panel:",
            "Display": "Visualización",
            "Percentages:": "Porcentajes:",
            "Show remaining instead of used": "Mostrar lo restante en lugar de lo usado",
            "Colors:": "Colores:",
            "Time-proportional warnings": "Avisos proporcionales al tiempo",
            "Popup style:": "Estilo del widget:",
            "Card": "Tarjeta",
            "Classic": "Clásico",
            "Sections": "Secciones",
            "Not signed in": "No conectado"
        },
        "it_IT": {
            "General": "Generale",
            "Panel": "Pannello",
            "Popup": "Popup",
            "7-Day Trend": "Tendenza 7 giorni",
            "left": "rimanente",
            "Resets:": "Si azzera:",
            "resets in": "si azzera tra",
            "d": "g",
            "h": "h",
            "m": "min",
            "Refresh": "Aggiorna",
            "Loading...": "Caricamento...",
            "Updated:": "Aggiornato:",
            "Updated {duration} ago": "Aggiornato {duration} fa",
            "Language:": "Lingua:",
            "System default": "Predefinito di sistema",
            "Refresh interval:": "Intervallo di aggiornamento:",
            "minutes": "minuti",
            "These options apply only when the widget is in a panel.": "Queste opzioni valgono solo quando il widget è in un pannello.",
            "Panel display": "Visualizzazione pannello",
            "Style:": "Stile:",
            "Ring": "Anello",
            "Text": "Testo",
            "Bar": "Barra",
            "Show in panel:": "Mostra nel pannello:",
            "Display": "Visualizzazione",
            "Percentages:": "Percentuali:",
            "Show remaining instead of used": "Mostra il rimanente invece dell'usato",
            "Colors:": "Colori:",
            "Time-proportional warnings": "Avvisi proporzionali al tempo",
            "Popup style:": "Stile widget:",
            "Card": "Scheda",
            "Classic": "Classico",
            "Sections": "Sezioni",
            "Not signed in": "Non connesso"
        },
        "pt_BR": {
            "General": "Geral",
            "Panel": "Painel",
            "Popup": "Janela pop-up",
            "7-Day Trend": "Tendência 7 dias",
            "left": "restante",
            "Resets:": "Reinicia:",
            "resets in": "reinicia em",
            "d": "d",
            "h": "h",
            "m": "min",
            "Refresh": "Atualizar",
            "Loading...": "Carregando...",
            "Updated:": "Atualizado:",
            "Updated {duration} ago": "Atualizado há {duration}",
            "Language:": "Idioma:",
            "System default": "Padrão do sistema",
            "Refresh interval:": "Intervalo de atualização:",
            "minutes": "minutos",
            "These options apply only when the widget is in a panel.": "Estas opções só valem quando o widget está num painel.",
            "Panel display": "Exibição do painel",
            "Style:": "Estilo:",
            "Ring": "Anel",
            "Text": "Texto",
            "Bar": "Barra",
            "Show in panel:": "Mostrar no painel:",
            "Display": "Exibição",
            "Percentages:": "Porcentagens:",
            "Show remaining instead of used": "Mostrar o restante em vez do usado",
            "Colors:": "Cores:",
            "Time-proportional warnings": "Avisos proporcionais ao tempo",
            "Popup style:": "Estilo do widget:",
            "Card": "Cartão",
            "Classic": "Clássico",
            "Sections": "Seções",
            "Not signed in": "Não conectado"
        },
        "ru_RU": {
            "General": "Общие",
            "Panel": "Панель",
            "Popup": "Всплывающее окно",
            "7-Day Trend": "Тренд за 7 дней",
            "left": "осталось",
            "Resets:": "Сброс:",
            "resets in": "сброс через",
            "d": "д",
            "h": "ч",
            "m": "мин",
            "Refresh": "Обновить",
            "Loading...": "Загрузка...",
            "Updated:": "Обновлено:",
            "Updated {duration} ago": "Обновлено {duration} назад",
            "Language:": "Язык:",
            "System default": "По умолчанию системы",
            "Refresh interval:": "Интервал обновления:",
            "minutes": "минут",
            "These options apply only when the widget is in a panel.": "Эти параметры действуют, только когда виджет находится на панели.",
            "Panel display": "Отображение панели",
            "Style:": "Стиль:",
            "Ring": "Кольцо",
            "Text": "Текст",
            "Bar": "Столбик",
            "Show in panel:": "Показывать в панели:",
            "Display": "Отображение",
            "Percentages:": "Проценты:",
            "Show remaining instead of used": "Показывать остаток вместо использованного",
            "Colors:": "Цвета:",
            "Time-proportional warnings": "Пропорциональные времени предупреждения",
            "Popup style:": "Стиль виджета:",
            "Card": "Карточка",
            "Classic": "Классический",
            "Sections": "Разделы",
            "Not signed in": "Не авторизован"
        },
        "pl_PL": {
            "General": "Ogólne",
            "Panel": "Panel",
            "Popup": "Okno podręczne",
            "7-Day Trend": "Trend 7-dniowy",
            "left": "pozostało",
            "Resets:": "Resetuje:",
            "resets in": "resetuje za",
            "d": "d",
            "h": "g",
            "m": "min",
            "Refresh": "Odśwież",
            "Loading...": "Ładowanie...",
            "Updated:": "Zaktualizowano:",
            "Updated {duration} ago": "Zaktualizowano {duration} temu",
            "Language:": "Język:",
            "System default": "Domyślny systemowy",
            "Refresh interval:": "Częstotliwość odświeżania:",
            "minutes": "minut",
            "These options apply only when the widget is in a panel.": "Te opcje działają tylko wtedy, gdy widżet jest na panelu.",
            "Panel display": "Wyświetlanie panelu",
            "Style:": "Styl:",
            "Ring": "Pierścień",
            "Text": "Tekst",
            "Bar": "Pasek",
            "Show in panel:": "Pokaż w panelu:",
            "Display": "Wyświetlanie",
            "Percentages:": "Wartości procentowe:",
            "Show remaining instead of used": "Pokazuj pozostałe zamiast zużytego",
            "Colors:": "Kolory:",
            "Time-proportional warnings": "Ostrzeżenia proporcjonalne do czasu",
            "Popup style:": "Styl widżetu:",
            "Card": "Karta",
            "Classic": "Klasyczny",
            "Sections": "Sekcje",
            "Not signed in": "Nie zalogowany"
        },
        "nl_NL": {
            "General": "Algemeen",
            "Panel": "Paneel",
            "Popup": "Pop-up",
            "7-Day Trend": "7-dagentrend",
            "left": "over",
            "Resets:": "Reset:",
            "resets in": "reset over",
            "d": "d",
            "h": "u",
            "m": "min",
            "Refresh": "Vernieuwen",
            "Loading...": "Laden...",
            "Updated:": "Bijgewerkt:",
            "Updated {duration} ago": "{duration} geleden bijgewerkt",
            "Language:": "Taal:",
            "System default": "Systeemstandaard",
            "Refresh interval:": "Vernieuwingsinterval:",
            "minutes": "minuten",
            "These options apply only when the widget is in a panel.": "Deze opties gelden alleen als de widget in een paneel staat.",
            "Panel display": "Panelweergave",
            "Style:": "Stijl:",
            "Ring": "Ring",
            "Text": "Tekst",
            "Bar": "Balk",
            "Show in panel:": "Tonen in paneel:",
            "Display": "Weergave",
            "Percentages:": "Percentages:",
            "Show remaining instead of used": "Resterend tonen in plaats van gebruikt",
            "Colors:": "Kleuren:",
            "Time-proportional warnings": "Tijdsproportionele waarschuwingen",
            "Popup style:": "Widgetstijl:",
            "Card": "Kaart",
            "Classic": "Klassiek",
            "Sections": "Secties",
            "Not signed in": "Niet ingelogd"
        },
        "tr_TR": {
            "General": "Genel",
            "Panel": "Panel",
            "Popup": "Açılır pencere",
            "7-Day Trend": "7 günlük eğilim",
            "left": "kaldı",
            "Resets:": "Sıfırlanma:",
            "resets in": "sıfırlanma",
            "d": "g",
            "h": "sa",
            "m": "dk",
            "Refresh": "Yenile",
            "Loading...": "Yükleniyor...",
            "Updated:": "Güncellendi:",
            "Updated {duration} ago": "{duration} önce güncellendi",
            "Language:": "Dil:",
            "System default": "Sistem varsayılanı",
            "Refresh interval:": "Yenileme aralığı:",
            "minutes": "dakika",
            "These options apply only when the widget is in a panel.": "Bu seçenekler yalnızca widget bir paneldeyken geçerlidir.",
            "Panel display": "Panel görünümü",
            "Style:": "Stil:",
            "Ring": "Halka",
            "Text": "Metin",
            "Bar": "Çubuk",
            "Show in panel:": "Panelde göster:",
            "Display": "Görünüm",
            "Percentages:": "Yüzdeler:",
            "Show remaining instead of used": "Kullanılan yerine kalanı göster",
            "Colors:": "Renkler:",
            "Time-proportional warnings": "Zamana orantılı uyarılar",
            "Popup style:": "Widget stili:",
            "Card": "Kart",
            "Classic": "Klasik",
            "Sections": "Bölümler",
            "Not signed in": "Giriş yapılmadı"
        },
        "ja_JP": {
            "General": "一般",
            "Panel": "パネル",
            "Popup": "ポップアップ",
            "7-Day Trend": "7日間トレンド",
            "left": "残り",
            "Resets:": "リセット:",
            "resets in": "リセットまで",
            "d": "日",
            "h": "時",
            "m": "分",
            "Refresh": "更新",
            "Loading...": "読み込み中...",
            "Updated:": "更新:",
            "Updated {duration} ago": "{duration}前に更新",
            "Language:": "言語:",
            "System default": "システムデフォルト",
            "Refresh interval:": "更新間隔:",
            "minutes": "分",
            "These options apply only when the widget is in a panel.": "これらのオプションは、ウィジェットがパネルにある場合にのみ有効です。",
            "Panel display": "パネル表示",
            "Style:": "スタイル:",
            "Ring": "リング",
            "Text": "テキスト",
            "Bar": "バー",
            "Show in panel:": "パネルに表示:",
            "Display": "表示",
            "Percentages:": "パーセンテージ:",
            "Show remaining instead of used": "使用量の代わりに残量を表示",
            "Colors:": "色:",
            "Time-proportional warnings": "時間比例の警告",
            "Popup style:": "ウィジェットスタイル:",
            "Card": "カード",
            "Classic": "クラシック",
            "Sections": "セクション",
            "Not signed in": "未ログイン"
        },
        "ko_KR": {
            "General": "일반",
            "Panel": "패널",
            "Popup": "팝업",
            "7-Day Trend": "7일 추세",
            "left": "남음",
            "Resets:": "초기화:",
            "resets in": "초기화까지",
            "d": "일",
            "h": "시",
            "m": "분",
            "Refresh": "새로고침",
            "Loading...": "로딩 중...",
            "Updated:": "업데이트:",
            "Updated {duration} ago": "{duration} 전에 업데이트됨",
            "Language:": "언어:",
            "System default": "시스템 기본값",
            "Refresh interval:": "새로고침 간격:",
            "minutes": "분",
            "These options apply only when the widget is in a panel.": "이 옵션은 위젯이 패널에 있을 때만 적용됩니다.",
            "Panel display": "패널 표시",
            "Style:": "스타일:",
            "Ring": "링",
            "Text": "텍스트",
            "Bar": "바",
            "Show in panel:": "패널에 표시:",
            "Display": "표시",
            "Percentages:": "백분율:",
            "Show remaining instead of used": "사용량 대신 남은 양 표시",
            "Colors:": "색상:",
            "Time-proportional warnings": "시간 비례 경고",
            "Popup style:": "위젯 스타일:",
            "Card": "카드",
            "Classic": "클래식",
            "Sections": "섹션",
            "Not signed in": "로그인 안됨"
        },
        "zh_CN": {
            "General": "常规",
            "Panel": "面板",
            "Popup": "弹出窗口",
            "7-Day Trend": "7天趋势",
            "left": "剩余",
            "Resets:": "重置:",
            "resets in": "重置剩余",
            "d": "天",
            "h": "时",
            "m": "分",
            "Refresh": "刷新",
            "Loading...": "加载中...",
            "Updated:": "更新时间:",
            "Updated {duration} ago": "{duration}前更新",
            "Language:": "语言:",
            "System default": "系统默认",
            "Refresh interval:": "刷新间隔:",
            "minutes": "分钟",
            "These options apply only when the widget is in a panel.": "这些选项仅在小部件位于面板中时生效。",
            "Panel display": "面板显示",
            "Style:": "样式:",
            "Ring": "环形",
            "Text": "文本",
            "Bar": "柱状",
            "Show in panel:": "在面板中显示:",
            "Display": "显示",
            "Percentages:": "百分比:",
            "Show remaining instead of used": "显示剩余而非已用",
            "Colors:": "颜色:",
            "Time-proportional warnings": "时间比例警告",
            "Popup style:": "小部件样式:",
            "Card": "卡片",
            "Classic": "经典",
            "Sections": "部分",
            "Not signed in": "未登录"
        },
        "zh_TW": {
            "General": "一般",
            "Panel": "面板",
            "Popup": "彈出視窗",
            "7-Day Trend": "7天趨勢",
            "left": "剩餘",
            "Resets:": "重置:",
            "resets in": "重置剩餘",
            "d": "天",
            "h": "時",
            "m": "分",
            "Refresh": "重新整理",
            "Loading...": "載入中...",
            "Updated:": "更新時間:",
            "Updated {duration} ago": "{duration}前更新",
            "Language:": "語言:",
            "System default": "系統預設",
            "Refresh interval:": "重新整理間隔:",
            "minutes": "分鐘",
            "These options apply only when the widget is in a panel.": "這些選項僅在小工具位於面板中時生效。",
            "Panel display": "面板顯示",
            "Style:": "樣式:",
            "Ring": "環形",
            "Text": "文字",
            "Bar": "柱狀",
            "Show in panel:": "在面板中顯示:",
            "Display": "顯示",
            "Percentages:": "百分比:",
            "Show remaining instead of used": "顯示剩餘而非已用",
            "Colors:": "顏色:",
            "Time-proportional warnings": "時間比例警告",
            "Popup style:": "小工具樣式:",
            "Card": "卡片",
            "Classic": "經典",
            "Sections": "區段",
            "Not signed in": "未登入"
        }
    })

    readonly property string systemLanguage: {
        let locale = Qt.locale().name
        return locale || "en_US"
    }

    function normalizeLanguageCode(code) {
        if (!code || code === "auto" || code === "system") {
            return "auto"
        }
        if (strings[code]) {
            return code
        }
        let shortCode = String(code).split(/[_-]/)[0].toLowerCase()
        for (let key in strings) {
            if (key.toLowerCase().indexOf(shortCode + "_") === 0) {
                return key
            }
        }
        return "auto"
    }

    function getEffectiveLanguage() {
        let normalized = normalizeLanguageCode(currentLanguage)
        if (normalized === "auto") {
            let sysLang = systemLanguage
            if (strings[sysLang]) {
                return sysLang
            }
            let langCode = sysLang.split(/[_-]/)[0].toLowerCase()
            for (let key in strings) {
                if (key.toLowerCase().indexOf(langCode + "_") === 0) {
                    return key
                }
            }
            return "en_US"
        }
        return normalized
    }

    function languageDisplayNames() {
        return [
            tr("System default"),
            "English",
            "Deutsch",
            "Magyar",
            "Français",
            "Español",
            "Italiano",
            "Português (Brasil)",
            "Русский",
            "Polski",
            "Nederlands",
            "Türkçe",
            "日本語",
            "한국어",
            "简体中文",
            "繁體中文"
        ]
    }

    function tr(text, params) {
        let v = version
        let lang = getEffectiveLanguage()
        let result = text

        if (strings[lang] && strings[lang][text]) {
            result = strings[lang][text]
        } else if (strings["en_US"] && strings["en_US"][text]) {
            result = strings["en_US"][text]
        }

        if (params && typeof params === "object") {
            for (let key in params) {
                result = result.split("{" + key + "}").join(String(params[key]))
            }
        }
        return v >= 0 ? result : result
    }

    function errorTitle(code) {
        switch (code) {
        case "cli_missing":
            return tr("agy CLI not found")
        case "not_signed_in":
            return tr("Not signed in")
        case "timeout":
            return tr("Request timed out")
        case "snapshot_missing":
            return tr("Snapshot file not found")
        case "payload_too_large":
            return tr("Output too large")
        case "parse_error":
        case "invalid_json":
            return tr("Could not read quota data")
        case "no_gemini_pools":
            return tr("No Gemini quota pools found")
        case "python_missing":
            return tr("Python 3 not found")
        case "empty_output":
            return tr("No usage data returned")
        case "missing_fetcher":
            return tr("Fetcher script not found")
        case "fetch_failed":
        default:
            return tr("Refresh failed")
        }
    }

    function errorDetail(code) {
        switch (code) {
        case "cli_missing":
            return tr("Install the official agy CLI and ensure it is on your PATH, or switch to Passive local snapshot mode in Source settings.")
        case "not_signed_in":
            return tr("Sign in to the official agy CLI in a terminal, then click Refresh.")
        case "timeout":
            return tr("The agy CLI did not finish in time. Click Refresh to try again, or switch to Passive local snapshot mode.")
        case "snapshot_missing":
            return tr("Create the snapshot file with 'mkdir -p ~/.cache/plasma-antigravity-usage && agy usage --json > ~/.cache/plasma-antigravity-usage/usage.json' or check the path in Source settings.")
        case "payload_too_large":
            return tr("The quota output exceeded the safety size limit. Check your agy CLI output or snapshot file.")
        case "parse_error":
        case "invalid_json":
            return tr("The output format was not recognized. Update the agy CLI or verify your snapshot JSON file.")
        case "no_gemini_pools":
            return tr("No Gemini quota entries were present in the output. Non-Gemini model pools are intentionally ignored.")
        case "python_missing":
            return tr("Install python3 so the fetcher script can normalize quota output.")
        case "empty_output":
            return tr("The data source returned empty output. Click Refresh to try again.")
        case "missing_fetcher":
            return tr("Reinstall the Antigravity Usage widget so fetch_usage.sh is available.")
        case "fetch_failed":
        default:
            return tr("The fetcher exited with an error. Click Refresh to retry or check Source settings.")
        }
    }
}
