package br.com.senicare

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings

class ToqueDoAlarme(context: Context) {
    private companion object {
        const val INTERVALO_MS = 1000L
        const val VERIFICACOES_EM_SILENCIO = 2
        val PADRAO_DE_VIBRACAO = longArrayOf(0, 600, 600)
    }

    private val contexto = context.applicationContext
    private val relogio = Handler(Looper.getMainLooper())
    private val audio = contexto.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val atributos = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ALARM)
        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
        .build()

    private var reprodutor: MediaPlayer? = null
    private var vibrando = false
    private var comVibracao = false
    private var silencios = 0
    private var fim = 0L

    private val vigia = object : Runnable {
        override fun run() {
            if (SystemClock.elapsedRealtime() >= fim) {
                parar()
                return
            }
            if (reprodutor == null) assumirSeEmSilencio()
            relogio.postDelayed(this, INTERVALO_MS)
        }
    }

    fun iniciar(som: Boolean, vibracao: Boolean, duracaoMs: Long) {
        parar()
        if (duracaoMs <= 0 || !(som || vibracao)) return
        fim = SystemClock.elapsedRealtime() + duracaoMs
        comVibracao = vibracao
        if (som) {
            relogio.postDelayed(vigia, INTERVALO_MS)
        } else {
            vibrar()
            relogio.postDelayed(::parar, duracaoMs)
        }
    }

    fun parar() {
        relogio.removeCallbacksAndMessages(null)
        silencios = 0
        reprodutor?.release()
        reprodutor = null
        if (vibrando) vibrador().cancel()
        vibrando = false
    }

    private fun assumirSeEmSilencio() {
        silencios = if (alarmeSoando()) 0 else silencios + 1
        if (silencios < VERIFICACOES_EM_SILENCIO) return
        reprodutor = criarReprodutor()
        if (comVibracao && !vibrando) vibrar()
    }

    private fun alarmeSoando(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
            audio.activePlaybackConfigurations.any {
                it.audioAttributes.usage == AudioAttributes.USAGE_ALARM
            }

    private fun criarReprodutor(): MediaPlayer? = listOfNotNull(
        RingtoneManager.getActualDefaultRingtoneUri(contexto, RingtoneManager.TYPE_ALARM),
        Settings.System.DEFAULT_ALARM_ALERT_URI,
        Settings.System.DEFAULT_RINGTONE_URI,
    ).firstNotNullOfOrNull(::tocar)

    private fun tocar(uri: Uri): MediaPlayer? {
        val novo = MediaPlayer()
        return try {
            novo.setAudioAttributes(atributos)
            novo.setDataSource(contexto, uri)
            novo.isLooping = true
            novo.prepare()
            novo.start()
            novo
        } catch (_: Exception) {
            novo.release()
            null
        }
    }

    private fun vibrar() {
        vibrando = true
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            vibrador().vibrate(VibrationEffect.createWaveform(PADRAO_DE_VIBRACAO, 0), atributos)
        } else {
            @Suppress("DEPRECATION")
            vibrador().vibrate(PADRAO_DE_VIBRACAO, 0, atributos)
        }
    }

    private fun vibrador(): Vibrator =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            (contexto.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager)
                .defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            contexto.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        }
}
