import Clipboard from "@stimulus-components/clipboard"

export default class extends Clipboard {
  static values = {
    successContent: { type: String, default: "Copied!" },
    successDuration: { type: Number, default: 2000 }
  }
}
