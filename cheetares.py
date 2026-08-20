#!/usr/bin/env python3
"""Cheetares, HTML ana sayfasi kullanan hafif masaustu tarayicisi."""

from __future__ import annotations

import sqlite3
import sys
from pathlib import Path
from urllib.parse import quote_plus

from PyQt6.QtCore import QDateTime, QSettings, QStandardPaths, QUrl, Qt
from PyQt6.QtGui import QAction
from PyQt6.QtWebEngineCore import QWebEngineDownloadRequest, QWebEnginePage, QWebEngineProfile
from PyQt6.QtWebEngineWidgets import QWebEngineView
from PyQt6.QtWidgets import QApplication, QDialog, QDialogButtonBox, QFileDialog, QLineEdit, QMainWindow, QMessageBox, QPushButton, QTableWidget, QTableWidgetItem, QTabWidget, QToolBar, QVBoxLayout

APP_NAME = "Cheetares"
HOME_PAGE = "https://cheetares.netlify.app/"
SEARCH_ENGINES = {
    "google": "https://www.google.com/search?q={query}",
    "duckduckgo": "https://duckduckgo.com/?q={query}",
    "yandex": "https://yandex.com.tr/search/?text={query}",
}


class HistoryStore:
    def __init__(self) -> None:
        location = QStandardPaths.writableLocation(QStandardPaths.StandardLocation.AppDataLocation)
        data_dir = Path(location)
        data_dir.mkdir(parents=True, exist_ok=True)
        self.connection = sqlite3.connect(data_dir / "history.sqlite3")
        self.connection.execute("CREATE TABLE IF NOT EXISTS history (id INTEGER PRIMARY KEY, url TEXT NOT NULL, title TEXT NOT NULL, visited_at TEXT NOT NULL)")
        self.connection.commit()

    def add(self, url: str, title: str) -> None:
        if not url or url == HOME_PAGE or url.startswith("data:"):
            return
        self.connection.execute("INSERT INTO history (url, title, visited_at) VALUES (?, ?, ?)", (url, title or url, QDateTime.currentDateTime().toString(Qt.DateFormat.ISODate)))
        self.connection.commit()

    def recent(self) -> list[tuple[str, str, str]]:
        return self.connection.execute("SELECT title, url, visited_at FROM history ORDER BY id DESC LIMIT 500").fetchall()

    def clear(self) -> None:
        self.connection.execute("DELETE FROM history")
        self.connection.commit()

    def close(self) -> None:
        self.connection.close()


class BrowserPage(QWebEnginePage):
    def __init__(self, window: "BrowserWindow", profile: QWebEngineProfile) -> None:
        super().__init__(profile, window)
        self.browser_window = window

    def createWindow(self, window_type: QWebEnginePage.WebWindowType) -> QWebEnginePage:
        return self.browser_window.add_tab(QUrl("about:blank"), True).page()


class BrowserView(QWebEngineView):
    def __init__(self, window: "BrowserWindow", profile: QWebEngineProfile) -> None:
        super().__init__(window)
        self.setPage(BrowserPage(window, profile))


class HistoryDialog(QDialog):
    def __init__(self, browser: "BrowserWindow") -> None:
        super().__init__(browser)
        self.browser = browser
        self.setWindowTitle("Geçmiş")
        self.resize(860, 520)
        layout = QVBoxLayout(self)
        self.table = QTableWidget(0, 3, self)
        self.table.setHorizontalHeaderLabels(["Başlık", "Adres", "Ziyaret zamanı"])
        self.table.setSelectionBehavior(QTableWidget.SelectionBehavior.SelectRows)
        self.table.setEditTriggers(QTableWidget.EditTrigger.NoEditTriggers)
        self.table.doubleClicked.connect(self.open_selected)
        layout.addWidget(self.table)
        buttons = QDialogButtonBox(QDialogButtonBox.StandardButton.Close, parent=self)
        clear = QPushButton("Geçmişi temizle", self)
        clear.clicked.connect(self.clear_history)
        buttons.addButton(clear, QDialogButtonBox.ButtonRole.DestructiveRole)
        buttons.rejected.connect(self.reject)
        layout.addWidget(buttons)
        self.refresh()

    def refresh(self) -> None:
        records = self.browser.history.recent()
        self.table.setRowCount(len(records))
        for row, record in enumerate(records):
            for column, value in enumerate(record):
                self.table.setItem(row, column, QTableWidgetItem(value))
        self.table.resizeColumnsToContents()
        self.table.horizontalHeader().setStretchLastSection(True)

    def open_selected(self) -> None:
        row = self.table.currentRow()
        if row >= 0:
            self.browser.navigate(QUrl(self.table.item(row, 1).text()))
            self.accept()

    def clear_history(self) -> None:
        answer = QMessageBox.question(self, "Geçmiş silinsin mi?", "Kaydedilmiş ziyaret geçmişi silinecek.", QMessageBox.StandardButton.Yes | QMessageBox.StandardButton.No)
        if answer == QMessageBox.StandardButton.Yes:
            self.browser.history.clear()
            self.refresh()


class BrowserWindow(QMainWindow):
    def __init__(self) -> None:
        super().__init__()
        self.setWindowTitle(APP_NAME)
        self.resize(1280, 820)
        self.setMinimumSize(900, 620)
        self.settings = QSettings(APP_NAME, APP_NAME)
        self.history = HistoryStore()
        self.profile = QWebEngineProfile("CheetaresProfile", self)
        self.profile.setPersistentCookiesPolicy(QWebEngineProfile.PersistentCookiesPolicy.ForcePersistentCookies)
        self.profile.downloadRequested.connect(self.save_download)
        self.tabs = QTabWidget(self)
        self.tabs.setDocumentMode(True)
        self.tabs.setTabsClosable(True)
        self.tabs.tabCloseRequested.connect(self.close_tab)
        self.tabs.currentChanged.connect(self.update_navigation)
        self.setCentralWidget(self.tabs)
        self.create_toolbar()
        self.add_tab(QUrl(HOME_PAGE))

    def create_toolbar(self) -> None:
        toolbar = QToolBar("Gezinme", self)
        toolbar.setMovable(False)
        self.addToolBar(toolbar)
        self.back_action = QAction("←", self, statusTip="Geri")
        self.back_action.triggered.connect(lambda: self.current_view().back())
        toolbar.addAction(self.back_action)
        self.forward_action = QAction("→", self, statusTip="İleri")
        self.forward_action.triggered.connect(lambda: self.current_view().forward())
        toolbar.addAction(self.forward_action)
        refresh = QAction("↻", self, statusTip="Yenile")
        refresh.triggered.connect(lambda: self.current_view().reload())
        toolbar.addAction(refresh)
        home = QAction("⌂", self, statusTip="Ana sayfa")
        home.triggered.connect(self.go_home)
        toolbar.addAction(home)
        self.address_bar = QLineEdit(self)
        self.address_bar.setPlaceholderText("Adres yazın veya arama yapın")
        self.address_bar.setClearButtonEnabled(True)
        self.address_bar.returnPressed.connect(self.navigate_from_address_bar)
        toolbar.addWidget(self.address_bar)
        new_tab = QAction("+", self, statusTip="Yeni sekme")
        new_tab.triggered.connect(lambda: self.add_tab(QUrl(HOME_PAGE), True))
        toolbar.addAction(new_tab)
        history = QAction("Geçmiş", self, statusTip="Ziyaret geçmişi")
        history.triggered.connect(lambda: HistoryDialog(self).exec())
        toolbar.addAction(history)

    def add_tab(self, url: QUrl, switch_to: bool = True) -> BrowserView:
        view = BrowserView(self, self.profile)
        index = self.tabs.addTab(view, "Yeni sekme")
        if switch_to:
            self.tabs.setCurrentIndex(index)
        view.urlChanged.connect(lambda changed, v=view: self.on_url_changed(v, changed))
        view.titleChanged.connect(lambda title, v=view: self.on_title_changed(v, title))
        view.loadFinished.connect(lambda ok, v=view: self.on_load_finished(v, ok))
        view.load(url)
        return view

    def current_view(self) -> BrowserView:
        return self.tabs.currentWidget()

    def close_tab(self, index: int) -> None:
        if self.tabs.count() == 1:
            self.go_home()
            return
        view = self.tabs.widget(index)
        self.tabs.removeTab(index)
        view.deleteLater()

    def navigate_from_address_bar(self) -> None:
        value = self.address_bar.text().strip()
        if not value:
            return
        if " " in value or ("." not in value and ":" not in value):
            engine = self.settings.value("search_engine", "google")
            url = SEARCH_ENGINES.get(engine, SEARCH_ENGINES["google"]).format(query=quote_plus(value))
            self.navigate(QUrl(url))
            return
        if "://" not in value and not value.startswith(("about:", "file:")):
            value = "https://" + value
        self.navigate(QUrl.fromUserInput(value))

    def navigate(self, url: QUrl) -> None:
        self.current_view().load(url)

    def go_home(self) -> None:
        self.navigate(QUrl(HOME_PAGE))

    def on_url_changed(self, view: BrowserView, url: QUrl) -> None:
        if view is self.current_view():
            self.address_bar.setText(url.toDisplayString())
        self.update_navigation()

    def on_title_changed(self, view: BrowserView, title: str) -> None:
        index = self.tabs.indexOf(view)
        if index >= 0:
            self.tabs.setTabText(index, (title or "Yeni sekme")[:32])
        if view is self.current_view():
            self.setWindowTitle(f"{title or APP_NAME} - {APP_NAME}")

    def on_load_finished(self, view: BrowserView, ok: bool) -> None:
        if ok:
            self.history.add(view.url().toString(), view.title())
        self.update_navigation()

    def update_navigation(self, _index: int | None = None) -> None:
        view = self.current_view()
        if not view:
            return
        self.back_action.setEnabled(view.history().canGoBack())
        self.forward_action.setEnabled(view.history().canGoForward())
        self.address_bar.setText(view.url().toDisplayString())
        self.setWindowTitle(f"{view.title() or APP_NAME} - {APP_NAME}")

    def save_download(self, download: QWebEngineDownloadRequest) -> None:
        suggested = str(Path.home() / "Downloads" / download.downloadFileName())
        destination, _ = QFileDialog.getSaveFileName(self, "Dosyayı kaydet", suggested)
        if not destination:
            download.cancel()
            return
        selected = Path(destination)
        download.setDownloadDirectory(str(selected.parent))
        download.setDownloadFileName(selected.name)
        download.accept()

    def closeEvent(self, event) -> None:  # type: ignore[override]
        self.history.close()
        super().closeEvent(event)


def main() -> int:
    app = QApplication(sys.argv)
    app.setApplicationName(APP_NAME)
    app.setOrganizationName(APP_NAME)
    window = BrowserWindow()
    window.show()
    return app.exec()


if __name__ == "__main__":
    raise SystemExit(main())
