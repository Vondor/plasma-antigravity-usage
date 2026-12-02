// SPDX-FileCopyrightText: 2026 izll
// SPDX-FileCopyrightText: 2026 Gabriel A. Devenyi
// SPDX-FileCopyrightText: 2026 Fabian Drywa
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.LocalStorage

// Usage and trend history cache backed by QtQuick.LocalStorage (SQLite),
// storing one JSON string per key. Always loaded lazily through a Loader in
// main.qml so distributions without the optional QML LocalStorage package
// fall back cleanly to hidden KConfigXT keys instead of failing to load.
Item {
    id: store

    property string dbName: "AntigravityUsageWidget"

    function db() {
        var d = LocalStorage.openDatabaseSync(store.dbName, "", "Antigravity Usage cache", 1000000)
        d.transaction(function(tx) {
            tx.executeSql("CREATE TABLE IF NOT EXISTS kv(key TEXT PRIMARY KEY, value TEXT)")
        })
        return d
    }

    function read(key) {
        var value = ""
        try {
            db().readTransaction(function(tx) {
                var rs = tx.executeSql("SELECT value FROM kv WHERE key = ?", [key])
                if (rs.rows.length > 0) {
                    value = rs.rows.item(0).value
                }
            })
        } catch (e) {
            console.log("Antigravity Usage: Cache read error:", e)
        }
        return value
    }

    function write(key, value) {
        try {
            db().transaction(function(tx) {
                tx.executeSql("INSERT OR REPLACE INTO kv(key, value) VALUES(?, ?)", [key, value])
            })
            return true
        } catch (e) {
            console.log("Antigravity Usage: Cache write error:", e)
            return false
        }
    }

    function remove(key) {
        try {
            db().transaction(function(tx) {
                tx.executeSql("DELETE FROM kv WHERE key = ?", [key])
            })
        } catch (e) {
            console.log("Antigravity Usage: Cache delete error:", e)
        }
    }
}
