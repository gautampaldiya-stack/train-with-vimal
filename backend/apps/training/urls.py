from django.urls import path
from rest_framework.routers import DefaultRouter

from . import views

router = DefaultRouter()
router.register("exercises", views.ExerciseViewSet, basename="exercise")
router.register("programs", views.ProgramViewSet, basename="program")
router.register(r"clients/(?P<client_pk>[0-9a-f-]+)/programs", views.ClientProgramViewSet,
                basename="client-program")
router.register(r"clients/(?P<client_pk>[0-9a-f-]+)/workouts", views.ClientWorkoutLogViewSet,
                basename="client-workout")
router.register("me/workouts", views.MyWorkoutViewSet, basename="my-workout")

urlpatterns = [
    path("exercise-picker/", views.ExercisePickerView.as_view(), name="exercise-picker"),
    path("me/train/", views.MyTrainView.as_view(), name="my-train"),
    path("me/train/remaining/", views.MyRemainingView.as_view(), name="my-remaining"),
    path("me/train/swaps/", views.MySwapsView.as_view(), name="my-swaps"),
    path("me/train/swaps/<int:pk>/", views.MySwapView.as_view(), name="my-swap"),
    path("clients/<uuid:client_pk>/train/week/", views.ClientWeekView.as_view(), name="client-train-week"),
    path("clients/<uuid:client_pk>/swaps/", views.ClientSwapsView.as_view(), name="client-swaps"),
    path("clients/<uuid:client_pk>/swaps/<int:pk>/", views.ClientSwapView.as_view(), name="client-swap"),
    path("me/exercise-prefs/<uuid:exercise_id>/", views.MyExercisePrefView.as_view(), name="my-exercise-pref"),
    *router.urls,
]
