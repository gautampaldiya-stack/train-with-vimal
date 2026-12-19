from django.urls import path
from . import views

urlpatterns = [
    path("clients/<uuid:client_pk>/packages/", views.ClientPackagesView.as_view(), name="client-packages"),
    path("clients/<uuid:client_pk>/packages/<uuid:pk>/", views.ClientPackageView.as_view(), name="client-package"),
    path("clients/<uuid:client_pk>/packages/<uuid:pk>/<str:what>/", views.ClientPackageActionView.as_view(),
         name="client-package-action"),
    path("me/package/", views.MyPackageView.as_view(), name="my-package"),
    path("me/package/past/", views.MyPastPackagesView.as_view(), name="my-package-past"),
    path("me/package/<uuid:pk>/", views.MyPackageDetailView.as_view(), name="my-package-detail"),
    path("me/package/<uuid:pk>/<str:what>/", views.MyPackageDetailView.as_view(), name="my-package-plan"),
    path("packages/options/", views.PackageOptionsView.as_view(), name="package-options"),
]
