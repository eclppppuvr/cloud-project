(function () {
  "use strict";

  var form = document.getElementById("note-form");
  var idInput = document.getElementById("note-id");
  var titleInput = document.getElementById("title");
  var bodyInput = document.getElementById("body");
  var cancelButton = document.getElementById("cancel");
  var message = document.getElementById("message");
  var list = document.getElementById("notes");

  function say(text, isError) {
    message.textContent = text || "";
    message.className = isError ? "error" : "";
  }

  function api(method, url, payload) {
    var options = { method: method, headers: {} };
    if (payload) {
      options.headers["Content-Type"] = "application/json";
      options.body = JSON.stringify(payload);
    }
    return fetch(url, options).then(function (response) {
      if (response.status === 204) { return null; }
      return response.json().then(function (data) {
        if (!response.ok) { throw new Error(data.error || "Ошибка запроса"); }
        return data;
      });
    });
  }

  function resetForm() {
    form.reset();
    idInput.value = "";
    cancelButton.hidden = true;
  }

  function render(notes) {
    list.textContent = "";
    notes.forEach(function (note) {
      var item = document.createElement("li");

      var title = document.createElement("h2");
      title.textContent = note.title;

      var body = document.createElement("p");
      body.textContent = note.body;

      var meta = document.createElement("small");
      meta.textContent = "слов: " + note.words + " · символов: " + note.chars +
        " · обновлено: " + note.updated_at;

      var actions = document.createElement("div");
      actions.className = "actions";

      var edit = document.createElement("button");
      edit.type = "button";
      edit.className = "secondary";
      edit.textContent = "Изменить";
      edit.addEventListener("click", function () {
        idInput.value = note.id;
        titleInput.value = note.title;
        bodyInput.value = note.body;
        cancelButton.hidden = false;
        titleInput.focus();
      });

      var remove = document.createElement("button");
      remove.type = "button";
      remove.className = "danger";
      remove.textContent = "Удалить";
      remove.addEventListener("click", function () {
        api("DELETE", "/api/notes/" + note.id)
          .then(function () { say("Заметка удалена"); return load(); })
          .catch(function (error) { say(error.message, true); });
      });

      actions.appendChild(edit);
      actions.appendChild(remove);
      [title, body, meta, actions].forEach(function (node) { item.appendChild(node); });
      list.appendChild(item);
    });
  }

  function load() {
    return api("GET", "/api/notes").then(render);
  }

  form.addEventListener("submit", function (event) {
    event.preventDefault();
    var payload = { title: titleInput.value, body: bodyInput.value };
    var id = idInput.value;
    var request = id ? api("PUT", "/api/notes/" + id, payload)
                     : api("POST", "/api/notes", payload);
    request
      .then(function () {
        say(id ? "Заметка обновлена" : "Заметка создана");
        resetForm();
        return load();
      })
      .catch(function (error) { say(error.message, true); });
  });

  cancelButton.addEventListener("click", function () { resetForm(); say(""); });

  load().catch(function (error) { say(error.message, true); });
})();
