from django.urls import path
from rest_framework.routers import DefaultRouter

from . import logs_views, views

router = DefaultRouter()
router.register("clients", views.ClientViewSet, basename="client")
router.register(r"clients/(?P<client_pk>[0-9a-f-]+)/notes", views.ClientNoteViewSet, basename="client-note")
router.register("invite-links", views.InviteLinkViewSet, basename="invite-link")
router.register("approvals", views.ApprovalViewSet, basename="approval")

urlpatterns = [
    path("join/<str:code>/", views.JoinLinkView.as_view(), name="join-link"),
    path("me/onboarding/", views.MyOnboardingView.as_view(), name="my-onboarding"),
    path("me/trainer/", views.MyTrainerView.as_view(), name="my-trainer"),
    path("me/compare/", views.MyCompareView.as_view(), name="my-compare"),
    path("me/account/", views.MyAccountView.as_view(), name="my-account"),
    path("me/activity/", views.MyActivityView.as_view(), name="my-activity"),
    path("me/data-export/", views.MyDataExportView.as_view(), name="my-data-export"),
    path("me/report/", views.MyProblemReportView.as_view(), name="my-report"),
    path("clients/<uuid:client_pk>/logs/summary/", logs_views.ClientLogSummaryView.as_view(), name="client-log-summary"),
    path("clients/<uuid:client_pk>/logs/compare/", logs_views.ClientLogCompareView.as_view(), name="client-log-compare"),
    path("clients/<uuid:client_pk>/logs/comment/", logs_views.ClientLogCommentView.as_view(), name="client-log-comment"),
    *router.urls,
]
