package com.bitdm.bitdm

import androidx.credentials.exceptions.CreateCredentialCancellationException
import androidx.credentials.exceptions.CreateCredentialNoCreateOptionException
import androidx.credentials.exceptions.CreateCredentialUnknownException
import androidx.credentials.exceptions.GetCredentialCancellationException
import androidx.credentials.exceptions.GetCredentialUnknownException
import androidx.credentials.exceptions.NoCredentialException
import org.junit.Assert.assertEquals
import org.junit.Test

/** Vom Fehler des Systems bleibt nur eine Kennung, nie sein Text. */
class PasswortmanagerKanalTest {
    private val geheim = "abandon about"

    @Test
    fun nurKennungen() {
        val faelle = listOf(
            CreateCredentialCancellationException(geheim) to "abgebrochen",
            GetCredentialCancellationException(geheim) to "abgebrochen",
            CreateCredentialNoCreateOptionException(geheim) to "nichtsDa",
            NoCredentialException(geheim) to "nichtsDa",
            CreateCredentialUnknownException(geheim) to "fehler",
            GetCredentialUnknownException(geheim) to "fehler",
            IllegalStateException(geheim) to "fehler",
        )
        for ((e, soll) in faelle) assertEquals(soll, PasswortmanagerKanal.kennung(e))
    }
}
