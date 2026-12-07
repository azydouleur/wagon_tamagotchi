import { Controller } from "@hotwired/stimulus"

// Sends the chat message with the Enter key. Shift + Enter adds a new line.
//
// <form data-controller="chat-form"> ... </form>
export default class extends Controller {
  static targets = ["send"]

  submit(event) {
    // isComposing: Enter is only confirming a character (accents, Asian keyboards)
    if (event.shiftKey || event.isComposing) return

    event.preventDefault() // no new line in the textarea
    if (event.repeat || event.target.value.trim() === "") return

    // Same as clicking the arrow: keeps the validations and the sound,
    // and does nothing while the button is disabled during the sending
    this.sendTarget.click()
  }
}
