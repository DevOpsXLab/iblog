# client-flutter

Public blog mobile app (Flutter). Read posts, search, filter by category and tag, like, comment.

Backend: [backend-monolith-go](https://github.com/iBlog/backend-monolith-go) on `:8080`.

## Structure (DDD)

```
lib/
  domain/          Post, Category, Comment, Tag, PostFilter, BlogRepository (interface)
  application/     BlogService (use cases)
  infrastructure/  HttpBlogRepository (REST client)
  presentation/    PostListPage, PostPage
  main.dart        wiring
```

## Run

```bash
flutter pub get
flutter run                                              # iOS sim / web: localhost:8080
flutter run --dart-define=API_URL=http://10.0.2.2:8080   # Android emulator
flutter test
```
