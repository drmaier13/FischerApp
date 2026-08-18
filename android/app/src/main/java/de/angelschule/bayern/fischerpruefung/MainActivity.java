package de.angelschule.bayern.fischerpruefung;

import android.annotation.SuppressLint;
import android.app.Activity;
import android.content.ActivityNotFoundException;
import android.content.Intent;
import android.graphics.Color;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.util.Log;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.webkit.CookieManager;
import android.webkit.RenderProcessGoneDetail;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceError;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;
import android.widget.Toast;
import android.window.OnBackInvokedDispatcher;

public final class MainActivity extends Activity {
    private static final String TAG = "FischerKlar";
    private static final String APP_URL = "https://angelschule.bayern/app/?platform=android";
    private static final String APP_HOST = "angelschule.bayern";
    private static final String APP_PATH = "/app";
    private static final String APP_USER_AGENT = "FischerKlarAndroid/1.0";
    private static final int CREAM = Color.rgb(247, 245, 239);
    private static final int PETROL = Color.rgb(15, 60, 69);
    private static final int CORAL = Color.rgb(238, 120, 95);

    private FrameLayout root;
    private WebView webView;
    private ProgressBar progressBar;
    private View errorView;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        getWindow().setStatusBarColor(PETROL);
        getWindow().setNavigationBarColor(CREAM);

        root = new FrameLayout(this);
        root.setBackgroundColor(CREAM);
        setContentView(root);

        progressBar = new ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal);
        progressBar.setMax(100);
        progressBar.setProgressTintList(android.content.res.ColorStateList.valueOf(CORAL));
        root.addView(progressBar, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                8
        ));

        if (createWebView(false)) {
            if (savedInstanceState == null || webView.restoreState(savedInstanceState) == null) {
                webView.loadUrl(APP_URL);
            }
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            getOnBackInvokedDispatcher().registerOnBackInvokedCallback(
                    OnBackInvokedDispatcher.PRIORITY_DEFAULT,
                    this::handleBackNavigation
            );
        }
    }

    @SuppressLint("SetJavaScriptEnabled")
    private boolean createWebView(boolean loadImmediately) {
        WebView createdView = null;
        try {
            createdView = new WebView(this);
            webView = createdView;
            root.addView(createdView, 0, new FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT,
                    ViewGroup.LayoutParams.MATCH_PARENT
            ));

            WebSettings settings = createdView.getSettings();
            settings.setJavaScriptEnabled(true);
            settings.setDomStorageEnabled(true);
            settings.setAllowFileAccess(false);
            settings.setAllowContentAccess(false);
            settings.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
            settings.setUserAgentString(settings.getUserAgentString() + " " + APP_USER_AGENT);

            CookieManager.getInstance().setAcceptCookie(true);
            CookieManager.getInstance().setAcceptThirdPartyCookies(createdView, false);

            createdView.setWebChromeClient(new WebChromeClient() {
                @Override
                public void onProgressChanged(WebView view, int newProgress) {
                    if (progressBar == null) return;
                    progressBar.setProgress(newProgress);
                    progressBar.setVisibility(newProgress >= 100 ? View.GONE : View.VISIBLE);
                }
            });

            createdView.setWebViewClient(new WebViewClient() {
                @Override
                public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
                    return handleNavigation(request.getUrl());
                }

                @Override
                public boolean shouldOverrideUrlLoading(WebView view, String url) {
                    return handleNavigation(Uri.parse(url));
                }

                @Override
                public void onReceivedError(WebView view, WebResourceRequest request, WebResourceError error) {
                    if (request.isForMainFrame()) {
                        Log.e(TAG, "Main page failed to load: " + error.getErrorCode());
                        showLoadError();
                    }
                }

                @Override
                public void onReceivedHttpError(WebView view, WebResourceRequest request, WebResourceResponse response) {
                    if (request.isForMainFrame() && response.getStatusCode() >= 400) {
                        Log.e(TAG, "Main page returned HTTP " + response.getStatusCode());
                        showLoadError();
                    }
                }

                @Override
                public boolean onRenderProcessGone(WebView view, RenderProcessGoneDetail detail) {
                    Log.e(TAG, "WebView renderer exited; crashed=" + detail.didCrash());
                    if (webView == view) webView = null;
                    discardWebView(view, true);
                    showLoadError();
                    return true;
                }
            });

            if (loadImmediately) createdView.loadUrl(APP_URL);
            return true;
        } catch (RuntimeException error) {
            Log.e(TAG, "WebView could not be created", error);
            if (webView == createdView) webView = null;
            discardWebView(createdView, false);
            showLoadError();
            return false;
        }
    }

    private void showLoadError() {
        if (isFinishing() || isDestroyed() || root == null || errorView != null) return;
        if (webView != null) {
            webView.stopLoading();
            webView.setVisibility(View.GONE);
        }
        if (progressBar != null) progressBar.setVisibility(View.GONE);

        LinearLayout panel = new LinearLayout(this);
        panel.setOrientation(LinearLayout.VERTICAL);
        panel.setGravity(Gravity.CENTER);
        panel.setPadding(48, 48, 48, 48);
        panel.setBackgroundColor(CREAM);

        TextView title = new TextView(this);
        title.setText(R.string.app_load_error_title);
        title.setTextColor(PETROL);
        title.setTextSize(22);
        title.setGravity(Gravity.CENTER);
        panel.addView(title, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
        ));

        TextView message = new TextView(this);
        message.setText(R.string.app_load_error_message);
        message.setTextColor(Color.DKGRAY);
        message.setTextSize(16);
        message.setGravity(Gravity.CENTER);
        LinearLayout.LayoutParams messageParams = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
        );
        messageParams.setMargins(0, 24, 0, 32);
        panel.addView(message, messageParams);

        Button retry = new Button(this);
        retry.setText(R.string.retry);
        retry.setOnClickListener(view -> retryLoading());
        panel.addView(retry, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
        ));

        errorView = panel;
        root.addView(panel, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT
        ));
    }

    private void retryLoading() {
        if (errorView != null) {
            root.removeView(errorView);
            errorView = null;
        }
        progressBar.setProgress(0);
        progressBar.setVisibility(View.VISIBLE);
        if (webView == null) {
            createWebView(true);
        } else {
            webView.setVisibility(View.VISIBLE);
            webView.loadUrl(APP_URL);
        }
    }

    private void discardWebView(WebView view, boolean rendererGone) {
        if (view == null) return;
        try {
            if (root != null) root.removeView(view);
            if (!rendererGone) view.stopLoading();
            view.setWebChromeClient(null);
            view.setWebViewClient(null);
            view.destroy();
        } catch (RuntimeException error) {
            Log.w(TAG, "WebView cleanup failed", error);
        }
    }

    private boolean handleNavigation(Uri uri) {
        String scheme = uri.getScheme();
        String host = uri.getHost();
        String path = uri.getPath();

        if ("https".equalsIgnoreCase(scheme)
                && APP_HOST.equalsIgnoreCase(host)
                && path != null
                && (path.equals(APP_PATH) || path.startsWith(APP_PATH + "/"))) {
            return false;
        }

        try {
            startActivity(new Intent(Intent.ACTION_VIEW, uri));
        } catch (ActivityNotFoundException error) {
            Toast.makeText(this, R.string.no_app_for_link, Toast.LENGTH_SHORT).show();
        }
        return true;
    }

    private void handleBackNavigation() {
        if (webView != null && webView.canGoBack()) {
            webView.goBack();
        } else {
            finish();
        }
    }

    @SuppressLint("GestureBackNavigation")
    @Override
    public void onBackPressed() {
        handleBackNavigation();
    }

    @Override
    protected void onSaveInstanceState(Bundle outState) {
        if (webView != null) webView.saveState(outState);
        super.onSaveInstanceState(outState);
    }

    @Override
    protected void onDestroy() {
        WebView currentView = webView;
        webView = null;
        discardWebView(currentView, false);
        progressBar = null;
        errorView = null;
        root = null;
        super.onDestroy();
    }
}
