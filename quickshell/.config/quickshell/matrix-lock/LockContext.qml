import QtQuick
import Quickshell
import Quickshell.Services.Pam

// Shared auth state for every screen's surface. PAM service: /etc/pam.d/hyprlock
// (which includes `login`), so the rules are the same as hyprlock's.
Scope {
    id: ctx
    signal unlocked()

    property string password: ""
    property string mask: ""            // katakana noise shown instead of the password
    property bool busy: false
    property bool failed: false
    property string message: ""
    property int failures: 0

    function setPassword(text) {
        if (text.length < mask.length) mask = mask.slice(0, text.length)
        while (mask.length < text.length)
            mask += Theme.katakana.charAt(Math.floor(Math.random() * Theme.katakana.length))
        password = text
        if (text.length) { failed = false; message = "" }
    }

    function submit() {
        if (busy || password === "") return
        busy = true
        failed = false
        message = ""
        pam.start()
    }

    PamContext {
        id: pam
        config: "hyprlock"
        onPamMessage: {
            if (responseRequired) respond(ctx.password)
            else if (messageIsError) ctx.message = message
        }
        onCompleted: result => {
            ctx.busy = false
            if (result === PamResult.Success) {
                ctx.unlocked()
            } else {
                ctx.failed = true
                ctx.failures++
                ctx.message = result === PamResult.MaxTries ? "too many attempts — wait a moment" : "access denied"
                ctx.password = ""
                ctx.mask = ""
            }
        }
        onError: err => {
            ctx.busy = false
            ctx.failed = true
            ctx.message = "pam error: " + PamError.toString(err)
        }
    }
}
