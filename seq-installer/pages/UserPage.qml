import QtQuick
import QtQuick.Layouts
import "../components"
import "../theme"

PageFrame {
    id: root
    title: controller.t("Make it yours", "Создайте пользователя")
    subtitle: !controller.isPreview
              ? controller.t("Choose your account and computer name.", "Задайте имя пользователя и компьютера.") :
                controller.t("Use a made-up account and test password. Nothing is saved or sent anywhere.",
                             "Используйте вымышленные данные и тестовый пароль. Ничего не сохраняется и не отправляется.")
    function updatePassword() {
        controller.passwordLength = password.text.length
        controller.passwordMatches = password.text.length > 0 && password.text === confirmation.text
    }
    function takePassword() {
        const secret = password.text
        password.clear()
        confirmation.clear()
        return secret
    }
    function validationMessage() {
        if (!controller.isPreview) {
            if (!controller.usernameValid)
                return controller.t("Enter a username.", "Введите имя пользователя.")
            if (!controller.hostnameValid)
                return "Use a computer name of 1–63 lowercase letters, digits or hyphens."
            if (controller.passwordLength === 0)
                return controller.t("Enter a password.", "Введите пароль.")
            if (!controller.passwordMatches)
                return controller.t("The passwords do not match.", "Пароли не совпадают.")
            return controller.t("Account details are complete.", "Данные пользователя заполнены.")
        }
        if (!controller.usernameValid)
            return controller.t("Enter a username. This preview adds no character or length policy.",
                                "Введите имя. В прототипе нет правил по символам или длине имени.")
        if (!controller.hostnameValid)
            return controller.t("Use a computer name of 1–63 lowercase letters, digits or hyphens.",
                                "Имя компьютера: 1–63 строчных латинских символа, цифры или дефисы.")
        if (controller.passwordLength === 0)
            return controller.t("Enter a test password. There is no minimum length or complexity rule.",
                                "Введите тестовый пароль. Минимальной длины и требований к сложности нет.")
        if (!controller.passwordMatches)
            return controller.t("The test passwords do not match.", "Тестовые пароли не совпадают.")
        return controller.t("Your test account is ready.", "Тестовые данные заполнены.")
    }
    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 18
        rowSpacing: 11
        Text {
            text: root.controller.t("Username", "Имя пользователя")
            color: InstallerTheme.muted
            font.pixelSize: 12
        }
        Input {
            objectName: "username"
            Layout.fillWidth: true
            text: root.controller.username
            placeholderText: "alex"
            onTextEdited: root.controller.username = text
        }
        Text {
            text: root.controller.t("Computer name", "Имя компьютера")
            color: InstallerTheme.muted
            font.pixelSize: 12
        }
        Input {
            objectName: "hostname"
            Layout.fillWidth: true
            text: root.controller.hostname
            maximumLength: 63
            onTextEdited: root.controller.hostname = text
        }
        Text {
            text: root.controller.isPreview ? root.controller.t("Test password", "Тестовый пароль") :
                                              root.controller.t("Password", "Пароль")
            color: InstallerTheme.muted
            font.pixelSize: 12
        }
        Input {
            id: password
            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
            objectName: "test-password"
            Layout.fillWidth: true
            placeholderText: root.controller.isPreview ? root.controller.t("Any test password",
                                                                           "Любой тестовый пароль") :
                                                         root.controller.t("Your account password", "Пароль пользователя")
            echoMode: showPassword.checked ? TextInput.Normal : TextInput.Password
            onTextChanged: root.updatePassword()
        }
        Text {
            text: root.controller.t("Confirm password", "Повторите пароль")
            color: InstallerTheme.muted
            font.pixelSize: 12
        }
        Input {
            id: confirmation
            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
            objectName: "confirm-password"
            Layout.fillWidth: true
            echoMode: showPassword.checked ? TextInput.Normal : TextInput.Password
            onTextChanged: root.updatePassword()
            onAccepted: if (root.controller.step === 7)
                            root.controller.next()
        }
    }
    Text {
        objectName: "account-validation"
        Layout.fillWidth: true
        text: root.validationMessage()
        color: root.controller.userValid ? InstallerTheme.success : InstallerTheme.muted
        font.pixelSize: 11
        wrapMode: Text.Wrap
    }
    Toggle {
        id: showPassword
        text: root.controller.isPreview ? root.controller.t("Show test password", "Показать тестовый пароль") :
                                          root.controller.t("Show password", "Показать пароль")
    }
    Toggle {
        visible: root.controller.hasDesktop
        text: root.controller.t("Sign in automatically", "Входить автоматически")
        checked: root.controller.automaticLogin
        onToggled: root.controller.automaticLogin = checked
    }
    Notice {
        Layout.fillWidth: true
        visible: root.controller.isPreview
        warning: true
        text: !root.controller.isPreview
              ? "Linux account tools validate the username before disk modification. No password complexity policy is imposed." :
                root.controller.t(
                    "Do not enter your real login password. This preview does not create accounts, configure sudo or change SDDM.",
                    "Не вводите настоящий пароль входа. Прототип не создаёт пользователей, не настраивает sudo и не меняет SDDM.")
    }
    Connections {
        target: root.controller
        function onClearSecrets() {
            password.clear()
            confirmation.clear()
            showPassword.checked = false
        }
    }
}
