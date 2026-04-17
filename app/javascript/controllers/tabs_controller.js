import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["tab", "panel"]

  connect() {
    this.showPanel(this.element.dataset.defaultTab || "single")
  }

  switch(event) {
    event.preventDefault()
    this.showPanel(event.currentTarget.dataset.tab)
  }

  showPanel(tabName) {
    this.tabTargets.forEach((tab) => {
      const isActive = tab.dataset.tab === tabName
      tab.setAttribute("aria-selected", isActive)
      tab.tabIndex = isActive ? 0 : -1
      tab.classList.toggle("home-mode-tab--active", isActive)
    })

    this.panelTargets.forEach((panel) => {
      panel.hidden = panel.dataset.panel !== tabName
    })
  }
}
